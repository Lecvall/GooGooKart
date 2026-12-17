"""Commandes Discord de GoogooBot sur le serveur GooGooKart."""
import argparse
import asyncio
from datetime import datetime
import io
import logging
import os

import discord
from discord import app_commands

from artefact import Refus
from configuration import BASE, DONNEES, JEU, lire_configuration
from gestion import DUREE_CONFIRMATION, Demandes, Gestion, lien_construction
from github import GitHub, JetonInstallation
from installation import Installation, ecrire_json


APPLICATION = 1583139348566507772
SERVEUR = discord.Object(id=1583138767114477570)
LOG = logging.getLogger(__name__)
MENTIONS = discord.AllowedMentions.none()


def erreur(exc):
    if isinstance(exc, Refus):
        return str(exc)
    LOG.error("Erreur du bot", exc_info=exc)
    return "Une erreur est survenue. Le détail figure dans les journaux du Pi."


def texte_sur(texte):
    return discord.utils.escape_markdown("".join(c if c.isprintable() else " " for c in texte))


def contenu_apercu(demande, apercu, changement):
    lignes = ["La tête de `main` a changé. Vérifiez le nouveau commit et confirmez de nouveau."] if changement else []
    lignes.extend([
        f"En ligne   `{apercu.actuelle}`", f"Version proposée   `{apercu.cible}`",
        f"Joueurs connectés   {apercu.joueurs}",
    ])
    pieces = []
    if apercu.historique in {"behind", "diverged"}:
        lignes.append("Les historiques de la version en ligne et de `main` ont divergé ou reculé.")
    if demande.action == "deploy":
        commits = [f"{sha}  {auteur}" + (f" ({login})" if login else "") + f"  {titre}"
                   for sha, auteur, login, titre in apercu.commits]
        if commits:
            lignes.append(f"{len(commits)} commit(s) à intégrer. La liste complète est jointe.")
            lignes.extend(texte_sur(ligne[:145]) for ligne in commits[:5])
            octets = "\n".join(commits).encode()
            if len(octets) > 8 * 1024**2:
                raise Refus("La comparaison est trop longue pour une confirmation dans Discord.")
            pieces.append(discord.File(io.BytesIO(octets), filename="commits.txt"))
        else:
            lignes.append("Aucun commit supplémentaire dans la version proposée.")
    if apercu.studio:
        lignes.append("Le studio de sons a changé. Son déploiement relève du propriétaire.")
    lignes.append(f"Confirmez dans les {DUREE_CONFIRMATION} secondes.")
    return "\n".join(lignes), pieces


class Confirmation(discord.ui.View):
    def __init__(self, bot, message, demande):
        super().__init__(timeout=DUREE_CONFIRMATION)
        self.bot, self.message, self.demande = bot, message, demande

    async def on_timeout(self):
        if self.demande.confirmee:
            return
        self.bot.demandes.terminer(self.demande)
        await self.bot.signaler(self.message, "Demande expirée. Relancez la commande.")

    @discord.ui.button(label="Confirmer", style=discord.ButtonStyle.primary)
    async def confirmer(self, interaction, bouton):
        try:
            self.bot.demandes.confirmer(self.demande, interaction.user.id)
        except Refus as exc:
            await interaction.response.send_message(str(exc), ephemeral=True)
            return
        self.stop()
        try:
            await interaction.response.defer()
        except discord.HTTPException:
            self.bot.demandes.terminer(self.demande)
            await self.bot.signaler(self.message, "Confirmation interrompue. Relancez la commande.")
            return
        operation = {
            "identifiant": self.demande.identifiant, "action": self.demande.action,
            "auteur": self.demande.auteur, "cible": self.demande.cible,
            "salon": self.message.channel.id, "message": self.message.id,
        }
        try:
            ecrire_json(self.bot.gestion.journal, operation)
        except Exception as exc:
            self.bot.demandes.terminer(self.demande)
            await self.bot.signaler(self.message, erreur(exc))
            return
        LOG.info("Confirmation de %s pour le commit %s par le compte Discord %s",
                 operation["action"], operation["cible"], operation["auteur"])
        await self.bot.suivre(self.message, self.demande, operation)


class GoogooBot(discord.Client):
    def __init__(self, gestion, config, reprise):
        super().__init__(intents=discord.Intents.none(), application_id=APPLICATION, allowed_mentions=MENTIONS)
        self.gestion, self.reprise = gestion, reprise
        self.reprise_en_cours = bool(reprise)
        self.demandes = Demandes(config.autorises)
        self.tree = app_commands.CommandTree(self)
        self.tree.add_command(app_commands.Command(name="deploy", description="Déployer la tête de main.",
                                                   callback=self.deploy), guild=SERVEUR)
        self.tree.add_command(app_commands.Command(name="rollback", description="Rétablir la version précédente.",
                                                   callback=self.rollback), guild=SERVEUR)
        self.tree.add_command(app_commands.Command(name="version", description="Afficher la version en ligne.",
                                                   callback=self.version), guild=SERVEUR)

    async def setup_hook(self):
        if self.user.id != APPLICATION:
            raise Refus("Le jeton Discord ne correspond pas à l’application GoogooBot.")
        await self.tree.sync(guild=SERVEUR)

    async def signaler(self, message, texte, lien=None):
        if lien:
            texte += f"\n[Construction GitHub]({lien})"
        try:
            await message.edit(content=texte, view=None, allowed_mentions=MENTIONS)
        except discord.HTTPException:
            LOG.exception("Impossible de mettre à jour le message Discord %s", message.id)

    async def confirmer_sur(self, message, demande, changement=False):
        try:
            apercu = await asyncio.to_thread(self.gestion.apercu, demande)
            texte, pieces = contenu_apercu(demande, apercu, changement)
            self.demandes.ouvrir(demande)
            await message.edit(content=texte, attachments=pieces, view=Confirmation(self, message, demande),
                               allowed_mentions=MENTIONS)
        except Exception as exc:
            self.demandes.terminer(demande)
            prefixe = "La tête de main a changé. " if changement else ""
            await self.signaler(message, prefixe + erreur(exc))

    async def demander(self, interaction, action):
        try:
            if self.reprise_en_cours:
                self.demandes.autoriser(interaction.user.id, action)
                raise Refus("Le bot termine la reprise de l’opération précédente.")
            demande = self.demandes.commencer(action, interaction.user.id)
        except Refus as exc:
            await interaction.response.send_message(str(exc), ephemeral=True)
            return
        try:
            await interaction.response.defer(ephemeral=True, thinking=True)
            message = await interaction.channel.send("Lecture de la version et des salons…", allowed_mentions=MENTIONS)
        except discord.HTTPException:
            self.demandes.terminer(demande)
            await interaction.edit_original_response(content="Impossible de publier le suivi dans ce salon.")
            return
        try:
            await interaction.delete_original_response()
        except discord.HTTPException:
            LOG.warning("Impossible de supprimer l’accusé de réception de la commande %s", action)
        await self.confirmer_sur(message, demande)

    async def deploy(self, interaction: discord.Interaction):
        await self.demander(interaction, "deploy")

    async def rollback(self, interaction: discord.Interaction):
        await self.demander(interaction, "rollback")

    async def version(self, interaction: discord.Interaction):
        versions = self.gestion.installation.versions()
        courante = versions.get("courante")
        if not courante:
            await interaction.response.send_message("La version en ligne n’a pas encore été déclarée.", ephemeral=True)
            return
        if versions.get("transaction"):
            resultat = versions.get("resultat", {})
            if resultat.get("identifiant") == versions["transaction"]["identifiant"]:
                texte = "Restauration à terminer par le propriétaire. Dernière version validée"
            else:
                texte = "Installation ou restauration en cours. Dernière version validée"
        else:
            texte = "Version enregistrée en ligne"
        date = int(datetime.fromisoformat(courante["date"]).timestamp())
        auteur = courante["auteur"]
        auteur = f"<@{auteur}>" if auteur.isascii() and auteur.isdecimal() else texte_sur(auteur)
        texte += f"\n`{courante['commit']}` (réseau `{courante['build']}`)\n<t:{date}:F> · {auteur}"
        await interaction.response.send_message(texte, allowed_mentions=MENTIONS)

    async def suivre(self, message, demande, operation):
        lien = lien_construction(operation)
        try:
            async def modifier(texte, url):
                await self.signaler(message, texte, url)
            resultat = await self.gestion.executer(operation, modifier)
        except Exception as exc:
            resultat = "Opération interrompue. " + erreur(exc)
        if resultat is None:
            self.gestion.effacer_operation()
            self.demandes.terminer(demande)
            nouvelle = self.demandes.commencer(demande.action, demande.auteur)
            await self.confirmer_sur(message, nouvelle, changement=True)
        else:
            LOG.info("Opération %s (%s) : %s", operation["identifiant"], operation["action"], resultat)
            await self.signaler(message, resultat, lien_construction(operation) or lien)
            self.gestion.effacer_operation()
            self.demandes.terminer(demande)

    async def on_ready(self):
        operation = self.reprise
        if not operation:
            return
        # on_ready peut se déclencher de nouveau après une reconnexion.
        self.reprise = None
        try:
            demande = self.demandes.commencer(operation["action"], operation["auteur"])
        except Refus:
            demande = None
        if demande:
            demande.confirmee = True
        try:
            salon = await self.fetch_channel(operation["salon"])
            if salon.guild.id != SERVEUR.id:
                raise Refus("Le message de suivi n’appartient pas au serveur configuré.")
            message = await salon.fetch_message(operation["message"])
        except Exception:
            self.gestion.effacer_operation()
            self.demandes.terminer(demande)
            self.reprise_en_cours = False
            LOG.exception("Reprise de l’opération %s. Message Discord inaccessible.", operation["identifiant"])
            return
        versions = self.gestion.installation.versions()
        resultat = versions.get("resultat", {})
        if resultat.get("identifiant") == operation["identifiant"]:
            texte = f"Le bot a redémarré. {resultat['message']}"
        elif not demande:
            texte = "Le bot a redémarré. Le compte à l’origine de l’opération n’est plus autorisé."
        elif operation.get("construction") and not versions.get("transaction"):
            self.reprise_en_cours = False
            await self.signaler(message, "Le bot a redémarré. Reprise du suivi.", lien_construction(operation))
            await self.suivre(message, demande, operation)
            return
        else:
            texte = "Le bot a redémarré avant l’installation. Relancez la commande."
        LOG.info("Reprise de l’opération %s : %s", operation["identifiant"], texte)
        await self.signaler(message, texte, lien_construction(operation))
        self.gestion.effacer_operation()
        self.demandes.terminer(demande)
        self.reprise_en_cours = False


def principal():
    os.umask(0o077)
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(name)s : %(message)s")
    parser = argparse.ArgumentParser(description="GoogooBot, déploiement Discord de GooGooKart.")
    actions = parser.add_subparsers(dest="action")
    init = actions.add_parser("initialiser", help="Déclarer la version actuellement installée.")
    init.add_argument("--commit", required=True)
    init.add_argument("--build", required=True)
    init.add_argument("--auteur", required=True)
    init.add_argument("--date", required=True)
    actions.add_parser("reprendre", help="Relancer la restauration locale après un incident.")
    args = parser.parse_args()
    installation = Installation(JEU, DONNEES, BASE)
    try:
        with installation.verrouiller():
            if args.action == "initialiser":
                date = datetime.fromisoformat(args.date)
                if date.tzinfo is None or not args.auteur.strip() or len(args.auteur) > 80:
                    raise Refus("Indiquez une date ISO 8601 avec fuseau et un auteur de 1 à 80 caractères.")
                installation.initialiser(args.commit, args.build, args.auteur, date.isoformat())
            elif args.action == "reprendre":
                print(installation.recuperer() or "Aucune restauration en attente.")
                if installation.versions().get("transaction"):
                    raise Refus("La restauration nécessite toujours l’intervention du propriétaire.")
            else:
                config = lire_configuration()
                github = GitHub(JetonInstallation(config.client_id, config.installation, config.cle))
                gestion = Gestion(github, installation)
                bot = GoogooBot(gestion, config, gestion.reprise())
                bot.run(config.discord, log_handler=None)
    except (ValueError, Refus) as exc:
        parser.exit(1, f"{erreur(exc)}\n")


if __name__ == "__main__":
    principal()
