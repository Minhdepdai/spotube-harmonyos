import router from '@ohos.router';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { SpotifyAuthService } from '../services/SpotifyAuthService';
import { KeystoreService } from '../services/KeystoreService';
import { HuksService } from '../services/HuksService';

const TAG = 'SettingsPage';
const DOMAIN = 0x0000;

@Entry
@Component
struct SettingsPage {
  @State private username: string = '';
  @State private version: string = '1.0.0';

  private auth = SpotifyAuthService.getInstance();
  private keystore = KeystoreService.getInstance();

  aboutToAppear(): void {
    this.loadProfile();
  }

  private async loadProfile(): Promise<void> {
    try {
      const token = this.keystore.getAccessToken();
      this.username = token ? 'Logged in' : 'Not logged in';
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'loadProfile failed: %{public}s', (err as Error).message);
    }
  }

  private async logout(): Promise<void> {
    try {
      this.keystore.clearTokens();
      await HuksService.getInstance().deleteKey();
      router.replaceUrl({ url: 'pages/LoginPage' });
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'logout failed: %{public}s', (err as Error).message);
    }
  }

  build() {
    Column() {
      Row() {
        Text('←')
          .fontSize(24)
          .fontColor($r('app.color.text_primary'))
          .width(40)
          .height(40)
          .textAlign(TextAlign.Center)
          .onClick(() => router.back())

        Text('Settings')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 16, bottom: 12 })

      Scroll() {
        Column({ space: 16 }) {
          Column({ space: 8 }) {
            Text('Account')
              .fontSize(14)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')

            Row() {
              Column({ space: 2 }) {
                Text('Status')
                  .fontSize(15)
                  .fontColor($r('app.color.text_primary'))
                Text(this.username)
                  .fontSize(13)
                  .fontColor($r('app.color.text_secondary'))
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
            }
            .width('100%')
            .padding(16)
            .backgroundColor($r('app.color.surface_card'))
            .borderRadius(8)
          }
          .width('100%')

          Column({ space: 8 }) {
            Text('Playback')
              .fontSize(14)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')

            Row() {
              Text('Audio quality')
                .fontSize(15)
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
              Text('High (256kbps)')
                .fontSize(13)
                .fontColor($r('app.color.text_secondary'))
            }
            .width('100%')
            .padding(16)
            .backgroundColor($r('app.color.surface_card'))
            .borderRadius(8)

            Row() {
              Text('Download quality')
                .fontSize(15)
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
              Text('High (256kbps)')
                .fontSize(13)
                .fontColor($r('app.color.text_secondary'))
            }
            .width('100%')
            .padding(16)
            .backgroundColor($r('app.color.surface_card'))
            .borderRadius(8)
          }
          .width('100%')

          Column({ space: 8 }) {
            Text('About')
              .fontSize(14)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')

            Row() {
              Text('Version')
                .fontSize(15)
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
              Text(this.version)
                .fontSize(13)
                .fontColor($r('app.color.text_secondary'))
            }
            .width('100%')
            .padding(16)
            .backgroundColor($r('app.color.surface_card'))
            .borderRadius(8)
          }
          .width('100%')

          Button('Logout')
            .width('100%')
            .height(48)
            .fontSize(15)
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.surface_card'))
            .onClick(() => this.logout())
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 24 })
      }
      .layoutWeight(1)
      .width('100%')
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.surface'))
  }
}
