/**
 * Grid tile for an album. Fixed 2-column layout width is driven by the parent.
 */

@Component
export struct AlbumCard {
  @Prop albumId: string = '';
  @Prop name: string = '';
  @Prop artistName: string = '';
  @Prop imageUrl: string = '';
  @Prop releaseYear: string = '';
  onTap: (albumId: string) => void = () => {};

  build() {
    Column({ space: 8 }) {
      if (this.imageUrl) {
        Image(this.imageUrl)
          .width('100%')
          .aspectRatio(1)
          .borderRadius(6)
          .objectFit(ImageFit.Cover)
          .alt($r('app.media.ic_logo'))
      } else {
        Column()
          .width('100%')
          .aspectRatio(1)
          .borderRadius(6)
          .backgroundColor($r('app.color.surface_card'))
      }

      Text(this.name)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')

      Text(this.subtitle())
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
    }
    .alignItems(HorizontalAlign.Start)
    .padding(8)
    .backgroundColor($r('app.color.surface_elevated'))
    .borderRadius(8)
    .onClick(() => this.onTap(this.albumId))
  }

  private subtitle(): string {
    const parts: string[] = [];
    if (this.artistName) parts.push(this.artistName);
    if (this.releaseYear) parts.push(this.releaseYear);
    return parts.join(' • ');
  }
}
