/**
 * App entry: service bootstrap and Spotify OAuth deep-link intake.
 *
 * Two delivery paths exist for the `spotube://auth` callback — the in-app Web
 * component intercepts it during a normal sign-in, and the OS routes it here
 * when Spotify hands back to a cold-started process. Both funnel through the
 * same pending-callback slot that SplashPage drains.
 */

import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { CacheService } from '../services/CacheService';
import { KeystoreService } from '../services/KeystoreService';
import { PlayerService } from '../services/PlayerService';
import { SpotifyAuthService } from '../services/SpotifyAuthService';

const TAG = 'EntryAbility';
const DOMAIN = 0x0000;
const REDIRECT_PREFIX = 'spotube://auth';

export default class EntryAbility extends UIAbility {
  async onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): Promise<void> {
    hilog.info(DOMAIN, TAG, 'onCreate');

    // Both stores are read synchronously later (token checks on the UI thread),
    // so they must be loaded into memory before any page renders.
    await KeystoreService.getInstance().init(this.context);
    await CacheService.getInstance().init(this.context);

    this.captureAuthCallback(want);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/SplashPage', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, TAG, 'loadContent failed: %{public}s', JSON.stringify(err));
      }
    });
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.captureAuthCallback(want);
  }

  onForeground(): void {
    hilog.info(DOMAIN, TAG, 'onForeground');
  }

  onBackground(): void {
    // Keep audio running — playback continues behind other apps.
    hilog.info(DOMAIN, TAG, 'onBackground');
  }

  onDestroy(): void {
    hilog.info(DOMAIN, TAG, 'onDestroy');
    PlayerService.getInstance().release();
  }

  private captureAuthCallback(want: Want): void {
    const uri = want?.uri;
    if (!uri || !uri.startsWith(REDIRECT_PREFIX)) return;

    hilog.info(DOMAIN, TAG, 'captured auth callback via deep link');
    SpotifyAuthService.pendingCallback = uri;
  }
}
