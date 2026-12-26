import express from 'express';
import path from 'path';
import fs from 'fs';
import { fileURLToPath } from 'url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const app = express();
const PORT = Number(process.env.PORT) || 3000;
const HOST = '0.0.0.0';

// Serve the actual Godot troop SVG sprites and JSON data directly (single source of truth).
app.use('/assets', express.static(path.join(__dirname, 'assets')));
app.use('/data', express.static(path.join(__dirname, 'data')));
app.use('/preview', express.static(path.join(__dirname, 'web_preview')));

// Direct download route for the clean Godot 4.8 project zip archive.
app.get('/download/master-mind-p4.zip', (_req, res) => {
  const zipPath = path.join(__dirname, 'master-mind-p4.zip');
  if (!fs.existsSync(zipPath)) {
    return res.status(404).send('master-mind-p4.zip not found.');
  }
  return res.download(zipPath, 'master-mind-p4.zip');
});

app.get('/download/master-mind-p3.zip', (_req, res) => {
  const zipPath = path.join(__dirname, 'master-mind-p3.zip');
  if (!fs.existsSync(zipPath)) {
    return res.redirect('/download/master-mind-p4.zip');
  }
  return res.download(zipPath, 'master-mind-p3.zip');
});

app.get('/download/master-mind-p2.zip', (_req, res) => {
  const zipPath = path.join(__dirname, 'master-mind-p2.zip');
  if (!fs.existsSync(zipPath)) {
    return res.redirect('/download/master-mind-p4.zip');
  }
  return res.download(zipPath, 'master-mind-p2.zip');
});

app.get('/download/master-mind-p1.zip', (_req, res) => {
  res.redirect('/download/master-mind-p4.zip');
});

app.get('/api/archive-info', (_req, res) => {
  const zipPath = path.join(__dirname, 'master-mind-p4.zip');
  if (!fs.existsSync(zipPath)) {
    return res.json({ available: false });
  }
  const stat = fs.statSync(zipPath);
  return res.json({
    available: true,
    filename: 'master-mind-p4.zip',
    bytes: stat.size,
  });
});

app.get('/', (_req, res) => {
  res.sendFile(path.join(__dirname, 'web_preview', 'index.html'));
});

app.listen(PORT, HOST, () => {
  console.log(`Master Mind preview listening on http://${HOST}:${PORT}`);
});
