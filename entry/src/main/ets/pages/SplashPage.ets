@Entry
@Component
struct SplashPage {
  @State private ready: boolean = false;

  aboutToAppear(): void {
    // TODO: check auth token → navigate to Home or Login
    setTimeout(() => {
      this.ready = true;
    }, 1000);
  }

  build() {
    Column({ space: 16 }) {
      Image($r('app.media.ic_logo'))
        .width(120)
        .height(120)

      Text('SpotTube')
        .fontSize(32)
        .fontWeight(FontWeight.Bold)
        .fontColor('#1DB954')

      if (this.ready) {
        // router.pushUrl({ url: 'pages/HomePage' })
      }
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#121212')
  }
}
