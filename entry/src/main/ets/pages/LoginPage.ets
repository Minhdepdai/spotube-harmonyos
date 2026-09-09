/**
 * Spotify OAuth login screen.
 *
 * Renders the Spotify authorize page in a Web component and intercepts the
 * `spotube://auth` redirect to complete the PKCE exchange.
 *
 * The auth URL is built asynchronously (SHA256 code challenge), so the Web
 * component is only mounted once `authUrl` is non-empty.
 */

import router from '@ohos.router';
import webview from '@ohos.web.webview';
import { promptAction } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { SpotifyAuthService } from '../services/SpotifyAuthService';

const TAG = 'LoginPage';
const DOMAIN = 0x0000;
const REDIRECT_PREFIX = 'spotube://auth';

/** Passed by SplashPage when a deep-link sign-in attempt failed. */
interface LoginParams {
  error: string;
}

@Entry
@Component
struct LoginPage {
  @State private authUrl: string = '';
  @State private buildError: string = '';
  @State private incomingError: string = '';
  @State private busy: boolean = false;
  private controller: webview.WebviewController = new webview.WebviewController();
  private auth = SpotifyAuthService.getInstance();

  aboutToAppear(): void {
    const params = router.getParams() as LoginParams;
    if (params && params.error) {
      this.incomingError = params.error;
    }
    this.prepareAuthUrl();
  }

  aboutToDisappear(): void {
    try {
      this.controller.destroy();
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'WebView destroy failed: %{public}s', (err as Error).message);
    }
  }

  private async prepareAuthUrl(): Promise<void> {
    try {
      this.authUrl = await this.auth.buildAuthUrl();
    } catch (err) {
      this.buildError = (err as Error).message;
      hilog.error(DOMAIN, TAG, 'buildAuthUrl failed: %{public}s', this.buildError);
    }
  }

  /**
   * Catches every navigation. Returning true blocks the load, which is what we
   * want for the custom-scheme redirect — the Web component can't handle it.
   *
   * The callback must return synchronously, so the token exchange is fired
   * detached and the UI flips to `busy` instead of awaiting it here.
   */
  private onLoadIntercept(event: OnLoadInterceptEvent): boolean {
    const url = event.data.getRequestUrl();
    if (!url.startsWith(REDIRECT_PREFIX)) {
      return false;
    }

    this.completeAuth(url);
    return true;
  }

  private async completeAuth(callbackUrl: string): Promise<void> {
    if (this.busy) return;
    this.busy = true;

    try {
      await this.auth.handleCallback(callbackUrl);
      promptAction.showToast({ message: 'Signed in to Spotify' });
      router.replaceUrl({ url: 'pages/HomePage' });
    } catch (err) {
      const message = (err as Error).message;
      hilog.error(DOMAIN, TAG, 'auth callback failed: %{public}s', message);
      this.incomingError = message;
      this.busy = false;
      // Fresh verifier/state are needed — the consumed pair is cleared on success only.
      await this.prepareAuthUrl();
    }
  }

  build() {
    Column() {
      this.header()

      if (this.incomingError) {
        this.errorBanner(this.incomingError)
      }

      if (this.authUrl) {
        Stack() {
          Web({ src: this.authUrl, controller: this.controller })
            .width('100%')
            .height('100%')
            .domStorageAccess(true)
            .javaScriptAccess(true)
            .onLoadIntercept((event) => this.onLoadIntercept(event))

          if (this.busy) {
            this.overlay('Finishing sign-in…')
          }
        }
        .layoutWeight(1)
        .width('100%')
      } else {
        this.placeholder()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.surface'))
  }

  @Builder
  private header() {
    Row() {
      Text('SpotTube')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.spotube_green'))

      Blank()

      Text('Cancel')
        .fontSize(14)
        .fontColor($r('app.color.text_secondary'))
        .onClick(() => {
          if (router.getLength() > 1) {
            router.back();
          } else {
            router.replaceUrl({ url: 'pages/SplashPage' });
          }
        })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 12, bottom: 12 })
  }

  @Builder
  private errorBanner(message: string) {
    Row({ space: 10 }) {
      Text(message)
        .fontSize(12)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)

      Text('✕')
        .fontSize(12)
        .fontColor($r('app.color.text_primary'))
        .onClick(() => {
          this.incomingError = '';
        })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 10, bottom: 10 })
    .backgroundColor($r('app.color.error_banner'))
  }

  @Builder
  private placeholder() {
    Column({ space: 16 }) {
      if (this.buildError) {
        Text('Could not start sign-in')
          .fontSize(16)
          .fontColor($r('app.color.text_primary'))

        Text(this.buildError)
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
          .textAlign(TextAlign.Center)
          .padding({ left: 32, right: 32 })

        Button('Try again')
          .backgroundColor($r('app.color.spotube_green'))
          .fontColor($r('app.color.text_inverse'))
          .onClick(() => {
            this.buildError = '';
            this.prepareAuthUrl();
          })
      } else {
        LoadingProgress()
          .width(48)
          .height(48)
          .color($r('app.color.spotube_green'))

        Text('Preparing Spotify sign-in…')
          .fontSize(14)
          .fontColor($r('app.color.text_secondary'))
      }
    }
    .layoutWeight(1)
    .width('100%')
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  private overlay(message: string) {
    Column() {
      LoadingProgress()
        .width(40)
        .height(40)
        .color($r('app.color.text_primary'))

      Text(message)
        .fontSize(13)
        .fontColor($r('app.color.text_primary'))
        .margin({ top: 12 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor($r('app.color.overlay_dim'))
  }
}
