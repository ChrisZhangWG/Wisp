const { Resvg } = require('@resvg/resvg-js');
const fs = require('node:fs');
const svg = fs.readFileSync(process.argv[2]);
const dir = process.argv[3];
fs.mkdirSync(dir, { recursive: true });
for (const size of [16, 32, 128, 256, 512]) {
  for (const scale of [1, 2]) {
    const renderer = new Resvg(svg, { fitTo: {mode: 'width', value: size * scale}, font: { loadSystemFonts: false } });
    const suffix = scale === 2 ? '@2x' : '';
    fs.writeFileSync(dir + '/icon_' + size + 'x' + size + suffix + '.png', renderer.render().asPng());
  }
}
