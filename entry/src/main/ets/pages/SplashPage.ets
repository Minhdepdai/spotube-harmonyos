/**
 * Boot screen: finishes a pending OAuth deep link, then routes on auth state.
 */

import router from '@ohos.router';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { SpotifyAuthService } from '../services/SpotifyAuthService';

const TAG = 'SplashPage';
const DOMAIN = 0x0000;

interface LoginParams {
  error: string;
}

@Entry
@Component
struct SplashPage {
  @State private status: string = '';
  @State private failed: boolean = false;
  private auth = SpotifyAuthService.getInstance();

  private isDestroyed: boolean = false;

  aboutToAppear(): void {
    this.bootstrap();
  }

  aboutToDisappear(): void {
    this.isDestroyed = true;
  }

  private async bootstrap(): Promise<void> {
    let callbackError = '';

    const callback = SpotifyAuthService.pendingCallback;
    if (callback) {
      SpotifyAuthService.pendingCallback = null;
      this.status = 'Completing sign-in…';
      try {
        await this.auth.handleCallback(callback);
      } catch (err) {
        callbackError = (err as Error).message;
        hilog.error(DOMAIN, TAG, 'deep-link auth failed: %{public}s', callbackError);
      }
    }

    if (this.isDestroyed) return;

    if (this.auth.isAuthenticated()) {
      router.replaceUrl({ url: 'pages/HomePage' });
      return;
    }

    this.failed = callbackError.length > 0;
    const params: LoginParams = { error: callbackError };
    if (this.isDestroyed) return;
    router.replaceUrl({
      url: 'pages/LoginPage',
      params: callbackError ? params : undefined,
    });
  }

  build() {
    Column({ space: 16 }) {
      Image($r('app.media.ic_logo'))
        .width(120)
        .height(120)

      Text('SpotTube')
        .fontSize(32)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.spotube_green'))

      if (this.status) {
        Row({ space: 10 }) {
          LoadingProgress()
            .width(20)
            .height(20)
            .color($r('app.color.spotube_green'))

          Text(this.status)
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
        }
        .margin({ top: 8 })
      } else if (this.failed) {
        Text('Sign-in did not complete — try again')
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
      } else {
        LoadingProgress()
          .width(28)
          .height(28)
          .color($r('app.color.spotube_green'))
          .margin({ top: 8 })
      }
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor($r('app.color.surface'))
  }
}
