// Regrouper les blocs du micro pour limiter les messages au fil principal.
class Micro extends AudioWorkletProcessor {
  constructor() {
    super();
    this.buffer = new Float32Array(1024);
    this.index = 0;
    this.port.onmessage = () => {
      this.port.postMessage(this.buffer.slice(0, this.index));
      this.port.postMessage(null);
      this.done = true;
    };
  }

  process(inputs) {
    if (this.done) return false;
    const channel = inputs[0][0];
    if (channel) {
      for (const sample of channel) {
        this.buffer[this.index++] = sample;
        if (this.index === this.buffer.length) {
          this.port.postMessage(this.buffer);
          this.index = 0;
        }
      }
    }
    return true;
  }
}
registerProcessor("micro", Micro);
