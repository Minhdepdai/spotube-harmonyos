/**
 * Grid tile for an artist — circular art, name, optional follower count.
 */

@Component
export struct ArtistCard {
  @Prop artistId: string = '';
  @Prop name: string = '';
  @Prop imageUrl: string = '';
  @Prop followers: number = 0;
  onTap: (artistId: string) => void = () => {};

  build() {
    Column({ space: 8 }) {
      if (this.imageUrl) {
        Image(this.imageUrl)
          .width('100%')
          .aspectRatio(1)
          .borderRadius('50%')
          .objectFit(ImageFit.Cover)
          .alt($r('app.media.ic_logo'))
      } else {
        Column()
          .width('100%')
          .aspectRatio(1)
          .borderRadius('50%')
          .backgroundColor($r('app.color.surface_card'))
      }

      Text(this.name)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
        .textAlign(TextAlign.Center)

      if (this.followers > 0) {
        Text(this.formatFollowers())
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
      }
    }
    .padding(8)
    .backgroundColor($r('app.color.surface_elevated'))
    .borderRadius(8)
    .onClick(() => this.onTap(this.artistId))
  }

  private formatFollowers(): string {
    if (this.followers >= 1_000_000) {
      return `${(this.followers / 1_000_000).toFixed(1)}M followers`;
    }
    if (this.followers >= 1_000) {
      return `${(this.followers / 1_000).toFixed(1)}K followers`;
    }
    return `${this.followers} followers`;
  }
}
