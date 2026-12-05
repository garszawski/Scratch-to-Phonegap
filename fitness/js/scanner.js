// Barcodescanner via de camera.
// Gebruikt de ingebouwde BarcodeDetector (Chrome/Android) of anders een meegeleverde
// polyfill (ZXing WebAssembly, MIT-licentie) – nodig voor Safari op iPhone.

const FORMATS = ['ean_13', 'ean_8', 'upc_a', 'upc_e', 'code_128'];
let detectorPromise = null;

function loadScript(src) {
  return new Promise((resolve, reject) => {
    const s = document.createElement('script');
    s.src = src;
    s.onload = resolve;
    s.onerror = () => reject(new Error('Kon ' + src + ' niet laden'));
    document.head.appendChild(s);
  });
}

async function getDetector() {
  if (!detectorPromise) {
    detectorPromise = (async () => {
      if ('BarcodeDetector' in window) {
        try {
          const supported = await window.BarcodeDetector.getSupportedFormats();
          const formats = FORMATS.filter((f) => supported.includes(f));
          if (formats.length) return new window.BarcodeDetector({ formats });
        } catch {
          /* val terug op polyfill */
        }
      }
      await loadScript(new URL('../vendor/barcode-detector.js', import.meta.url).href);
      const api = window.BarcodeDetectionAPI;
      const wasmUrl = new URL('../vendor/zxing_reader.wasm', import.meta.url).href;
      api.setZXingModuleOverrides({
        locateFile: (path, prefix) => (path.endsWith('.wasm') ? wasmUrl : prefix + path),
      });
      return new api.BarcodeDetector({ formats: FORMATS });
    })();
    detectorPromise.catch(() => {
      detectorPromise = null;
    });
  }
  return detectorPromise;
}

/**
 * Start de camera in `video` en roept onCode(code) aan zodra er een barcode is gevonden.
 * Geeft een stop()-functie terug.
 */
export async function startScanner(video, onCode, onStatus = () => {}) {
  if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
    throw new Error('Camera wordt niet ondersteund in deze browser.');
  }
  onStatus('Camera starten…');
  const stream = await navigator.mediaDevices.getUserMedia({
    video: { facingMode: { ideal: 'environment' }, width: { ideal: 1280 }, height: { ideal: 720 } },
    audio: false,
  });
  video.setAttribute('playsinline', '');
  video.muted = true;
  video.srcObject = stream;
  await video.play().catch(() => {});

  onStatus('Scanner laden…');
  const detector = await getDetector();
  onStatus('Richt de camera op de barcode');

  let stopped = false;
  let busy = false;
  const timer = setInterval(async () => {
    if (stopped || busy || video.readyState < 2) return;
    busy = true;
    try {
      const codes = await detector.detect(video);
      const hit = codes.find((c) => /^\d{8,14}$/.test(c.rawValue));
      if (hit && !stopped) {
        stop();
        if (navigator.vibrate) navigator.vibrate(60);
        onCode(hit.rawValue);
      }
    } catch (err) {
      console.warn(err);
    } finally {
      busy = false;
    }
  }, 220);

  function stop() {
    stopped = true;
    clearInterval(timer);
    stream.getTracks().forEach((t) => t.stop());
    video.srcObject = null;
  }
  return stop;
}

/** Barcode uit een foto lezen (alternatief als live scannen niet lukt). */
export async function scanImageFile(file) {
  const detector = await getDetector();
  const bitmap = await createImageBitmap(file);
  const codes = await detector.detect(bitmap);
  const hit = codes.find((c) => /^\d{8,14}$/.test(c.rawValue));
  return hit ? hit.rawValue : null;
}
