export function formatDuration(ms: number): string {
  const totalSec = Math.floor(ms / 1000);
  const min = Math.floor(totalSec / 60);
  const sec = totalSec % 60;
  return `${min}:${sec.toString().padStart(2, '0')}`;
}

export function durationMatch(trackMs: number, videoSec: number, toleranceSec: number = 10): boolean {
  return Math.abs(trackMs / 1000 - videoSec) <= toleranceSec;
}
