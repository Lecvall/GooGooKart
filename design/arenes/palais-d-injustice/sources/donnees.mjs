// SOURCE DE VÉRITÉ DU PLAN. Changer une valeur ici, puis relancer generer.sh.
// Repère de Godot : x = est, y = haut, z = sud, en mètres, origine au centre de l'arène.
// bancs, tables, livres : [centre x, centre z, largeur en x, profondeur en z, hauteur]
// cubes, departs : [x, y, z] ; arbres : [x, z] ; « ouverture » : intervalle sans garde-corps.
export const contour=[[-41,-39],[41,-39],[48,-32],[48,32],[41,39],[-41,39],[-48,32],[-48,-32]];
export const estrade={x0:-22,x1:22,z0:-39,z1:-27,y:3,ouverture:[-8,8]};
export const rampesNord=[{x0:-39,x1:-22,z0:-39,z1:-29},{x0:22,x1:39,z0:-39,z1:-29}];
export const jures={x0:38,x1:48,z0:-8,z1:14,y:2,rampes:[[-20,-8],[14,26]],ouverture:[-1,7]};
export const cage={x0:-48,x1:-36,z0:-10,z1:14,ouverture:[-2,6]};
export const disque={x:0,z:-6,r:6};
export const pivot={x:24,y:8.5,z:-42};
export const barre={x:0,z:9,r:3.5};
export const bancs=[[-19.5,16,16,2.2,1.6],[19,16,15,2.2,1.6],[-16,27,16,2.2,1.6],[21,27,18,2.2,1.6]];
export const tables=[[-19.5,-3.5,3,8,1.6],[19.5,-3.5,3,8,1.6]];
export const livres=[[-27.8,-17.5,4,4,4],[27.8,-17.5,4,4,4]];
export const cubes=[[0,0,-6],[0,3,-34],[43,2,3],[-42,0,2],[-18,0,21.5],[20,0,21.5]];
export const departs=[[-15,3,-33],[15,3,-33],[31,0,-9],[30,0,6],[28,0,34],[0,0,34],[-28,0,34],[-34,0,-16]];
export const arbres=[[-38,28],[38,33],[2,23]];
