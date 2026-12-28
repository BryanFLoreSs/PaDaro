import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL, fileURLToPath } from 'node:url';
import { chromium } from '../../admin-web/node_modules/playwright-core/index.mjs';
import { SCENES } from './scenes.mjs';
import { buildStageHtml } from './template.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, '../..');
const OUT_DIR = path.join(ROOT, 'build', 'demo-video');
const AUDIO_DIR = path.join(OUT_DIR, 'audio');
const FRAMES_DIR = path.join(OUT_DIR, 'frames');
const CLIPS_DIR = path.join(OUT_DIR, 'clips');

for (const dir of [OUT_DIR, AUDIO_DIR, FRAMES_DIR, CLIPS_DIR]) {
  fs.mkdirSync(dir, { recursive: true });
}

function run(bin, args) {
  return execFileSync(bin, args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
}

function assetUrl(relPath) {
  return pathToFileURL(path.join(ROOT, relPath)).href;
}

const assets = {
  fonts: {
    jakartaBold: assetUrl('mobile/assets/fonts/PlusJakartaSans-Bold.ttf'),
    jakartaExtraBold: assetUrl('mobile/assets/fonts/PlusJakartaSans-ExtraBold.ttf'),
    interRegular: assetUrl('mobile/assets/fonts/Inter-Regular.ttf'),
    interMedium: assetUrl('mobile/assets/fonts/Inter-Medium.ttf'),
    interSemiBold: assetUrl('mobile/assets/fonts/Inter-SemiBold.ttf'),
    interBold: assetUrl('mobile/assets/fonts/Inter-Bold.ttf'),
  },
  images: {
    glyphForest: assetUrl('landing/assets/padaro-glyph-forest.svg'),
    glyphWhite: assetUrl('landing/assets/padaro-glyph-white.svg'),
    explore: assetUrl('landing/assets/app-explore.webp'),
    hero: assetUrl('mobile/assets/art/home_farming_hero.png'),
    drill: assetUrl('mobile/assets/equipment/drill.jpg'),
    cutter: assetUrl('mobile/assets/equipment/cutter.jpg'),
    ladder: assetUrl('mobile/assets/equipment/ladder.jpg'),
    wheelbarrow: assetUrl('mobile/assets/equipment/wheelbarrow.jpg'),
  },
};

console.log('1/4 Generating voiceover audio (macOS say + ffmpeg)...');
const sceneDurations = new Map();
for (const scene of SCENES) {
  const aiffPath = path.join(AUDIO_DIR, `${scene.id}.aiff`);
  const wavPath = path.join(AUDIO_DIR, `${scene.id}.wav`);
  run('say', ['-v', 'Samantha', '-r', '178', '-o', aiffPath, scene.narration]);
  run('ffmpeg', [
    '-y',
    '-i',
    aiffPath,
    '-af',
    'apad=pad_dur=0.8',
    '-ar',
    '48000',
    '-ac',
    '2',
    wavPath,
  ]);
  const durStr = run('ffprobe', [
    '-v',
    'error',
    '-show_entries',
    'format=duration',
    '-of',
    'default=noprint_wrappers=1:nokey=1',
    wavPath,
  ]).trim();
  const duration = Number.parseFloat(durStr);
  sceneDurations.set(scene.id, duration);
  console.log(`  - ${scene.id}: ${duration.toFixed(2)}s`);
}

console.log('2/4 Rendering 1920x1080 storyboard frames with Playwright...');
const stagePath = path.join(OUT_DIR, 'stage.html');
fs.writeFileSync(stagePath, buildStageHtml(assets), 'utf8');

const browser = await chromium.launch({
  headless: true,
  args: ['--no-sandbox', '--allow-file-access-from-files'],
});

const sceneFrames = new Map();
try {
  const page = await browser.newPage({ viewport: { width: 1920, height: 1080 } });
  await page.goto(pathToFileURL(stagePath).href, { waitUntil: 'load' });
  await page.evaluate(() => document.fonts.ready);

  for (const scene of SCENES) {
    const frames = [];
    for (let i = 0; i < scene.beats.length; i += 1) {
      await page.evaluate(
        ({ s, idx }) => {
          window.renderBeat(s, idx);
        },
        { s: scene, idx: i },
      );
      await page.waitForTimeout(120);
      const framePath = path.join(FRAMES_DIR, `${scene.id}_beat${i}.png`);
      await page.screenshot({ path: framePath });
      frames.push(framePath);
      console.log(`  - ${path.basename(framePath)}`);
    }
    sceneFrames.set(scene.id, frames);
  }
} finally {
  await browser.close();
}

console.log('3/4 Encoding per-scene video clips...');
const clipPaths = [];
for (const scene of SCENES) {
  const wavPath = path.join(AUDIO_DIR, `${scene.id}.wav`);
  const frames = sceneFrames.get(scene.id);
  const totalDur = sceneDurations.get(scene.id);
  const beatDur = totalDur / frames.length;
  const clipPath = path.join(CLIPS_DIR, `${scene.id}.mp4`);

  const args = ['-y'];
  for (const frame of frames) {
    args.push('-loop', '1', '-t', beatDur.toFixed(3), '-i', frame);
  }
  args.push('-i', wavPath);

  const scaleChains = frames.map((_, idx) => `[${idx}:v]scale=1920:1080,setsar=1[v${idx}]`).join(';');
  const concatInputs = frames.map((_, idx) => `[v${idx}]`).join('');
  const audioInputIdx = frames.length;
  const filterComplex = `${scaleChains};${concatInputs}concat=n=${frames.length}:v=1:a=0,format=yuv420p[v]`;

  args.push(
    '-filter_complex',
    filterComplex,
    '-map',
    '[v]',
    '-map',
    `${audioInputIdx}:a`,
    '-c:v',
    'libx264',
    '-r',
    '30',
    '-preset',
    'medium',
    '-crf',
    '19',
    '-c:a',
    'aac',
    '-b:a',
    '192k',
    '-shortest',
    clipPath,
  );

  run('ffmpeg', args);
  clipPaths.push(clipPath);
  console.log(`  - ${path.basename(clipPath)}`);
}

console.log('4/4 Concatenating final MP4...');
const concatListPath = path.join(OUT_DIR, 'concat.txt');
fs.writeFileSync(
  concatListPath,
  clipPaths.map((p) => `file '${p.replaceAll("'", "'\\''")}'`).join('\n'),
  'utf8',
);

const finalVideoPath = path.join(OUT_DIR, 'padaro-demo.mp4');
run('ffmpeg', [
  '-y',
  '-f',
  'concat',
  '-safe',
  '0',
  '-i',
  concatListPath,
  '-c',
  'copy',
  '-movflags',
  '+faststart',
  finalVideoPath,
]);

const stats = fs.statSync(finalVideoPath);
const totalFinalDur = run('ffprobe', [
  '-v',
  'error',
  '-show_entries',
  'format=duration',
  '-of',
  'default=noprint_wrappers=1:nokey=1',
  finalVideoPath,
]).trim();

console.log(
  `\nDone! Generated ${finalVideoPath} (${Number.parseFloat(totalFinalDur).toFixed(2)}s, ${(stats.size / (1024 * 1024)).toFixed(2)} MB)`,
);
