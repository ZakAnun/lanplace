// Local Hypium's platform stub returns an empty string for every byte sequence.
namespace util {
  export class TextDecoder {
    static create(): TextDecoder {
      return new TextDecoder();
    }

    decodeToString(input: Uint8Array): string {
      let result = '';
      let i = 0;
      while (i < input.length) {
        const first = input[i++];
        if (first < 0x80) {
          result += String.fromCharCode(first);
          continue;
        }
        if (first < 0xC2 || first > 0xF4) {
          result += '\uFFFD';
          continue;
        }
        let remaining = first < 0xE0 ? 1 : first < 0xF0 ? 2 : 3;
        let code = first & (0x3F >> remaining);
        let lower = first === 0xE0 ? 0xA0 : first === 0xF0 ? 0x90 : 0x80;
        let upper = first === 0xED ? 0x9F : first === 0xF4 ? 0x8F : 0xBF;
        while (remaining > 0 && i < input.length && input[i] >= lower && input[i] <= upper) {
          code = (code << 6) | (input[i++] & 0x3F);
          lower = 0x80;
          upper = 0xBF;
          remaining--;
        }
        result += remaining === 0 ? String.fromCodePoint(code) : '\uFFFD';
      }
      return result;
    }
  }
}
export default util;
