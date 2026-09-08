/**
 * Shared placeholder for empty, loading-failed, and not-yet-configured states.
 */

@Component
export struct EmptyState {
  @Prop title: string = '';
  @Prop detail: string = '';
  @Prop actionLabel: string = '';
  onAction: () => void = () => {};

  build() {
    Column({ space: 12 }) {
      Text(this.title)
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .textAlign(TextAlign.Center)

      if (this.detail) {
        Text(this.detail)
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
          .textAlign(TextAlign.Center)
          .lineHeight(20)
          .padding({ left: 28, right: 28 })
      }

      if (this.actionLabel) {
        Button(this.actionLabel)
          .fontSize(13)
          .height(36)
          .backgroundColor($r('app.color.spotube_green'))
          .fontColor('#000000')
          .margin({ top: 4 })
          .onClick(() => this.onAction())
      }
    }
    .width('100%')
    .padding({ top: 56, bottom: 56 })
    .justifyContent(FlexAlign.Center)
  }
}
