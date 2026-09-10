/**
 * Main shell: top bar, the three library tabs, and the persistent transport.
 *
 * Tabs keeps each TabContent alive, so search queries and loaded lists survive
 * switching — but its built-in bar is hidden (barHeight 0) in favour of a custom
 * bottom row, which lets PlayerBar sit between the content and the nav.
 */

import router from '@ohos.router';
import { SpotifyAuthService } from '../services/SpotifyAuthService';
import { PlayerService } from '../services/PlayerService';
import { CacheService } from '../services/CacheService';
import { PlayerBar } from '../components/PlayerBar';
import { HomeView } from '../views/HomeView';
import { SearchView } from '../views/SearchView';
import { LibraryView } from '../views/LibraryView';

@Component
struct NavItem {
  @Prop glyph: string = '';
  @Prop label: string = '';
  @Prop active: boolean = false;
  onSelect: () => void = () => {};

  build() {
    Column({ space: 3 }) {
      Text(this.glyph)
        .fontSize(20)
        .fontColor(this.active ? $r('app.color.text_primary') : $r('app.color.text_secondary'))

      Text(this.label)
        .fontSize(10)
        .fontColor(this.active ? $r('app.color.text_primary') : $r('app.color.text_secondary'))
    }
    .layoutWeight(1)
    .height(56)
    .justifyContent(FlexAlign.Center)
    .onClick(() => this.onSelect())
  }
}

@Entry
@Component
struct HomePage {
  @State private selectedTab: number = 0;
  private auth = SpotifyAuthService.getInstance();
  private player = PlayerService.getInstance();

  build() {
    Column() {
      this.topBar()

      Tabs({ barPosition: BarPosition.End, index: this.selectedTab }) {
        TabContent() {
          HomeView()
        }
        .tabBar('Home')

        TabContent() {
          SearchView()
        }
        .tabBar('Search')

        TabContent() {
          LibraryView()
        }
        .tabBar('Library')
      }
      .barHeight(0)
      .scrollable(true)
      .animationDuration(200)
      .backgroundColor($r('app.color.surface'))
      .onChange((index: number) => {
        this.selectedTab = index;
      })
      .layoutWeight(1)
      .width('100%')

      PlayerBar()

      Row() {
        NavItem({
          glyph: '⌂',
          label: 'Home',
          active: this.selectedTab === 0,
          onSelect: () => { this.selectedTab = 0; },
        })
        NavItem({
          glyph: '⌕',
          label: 'Search',
          active: this.selectedTab === 1,
          onSelect: () => { this.selectedTab = 1; },
        })
        NavItem({
          glyph: '♫',
          label: 'Library',
          active: this.selectedTab === 2,
          onSelect: () => { this.selectedTab = 2; },
        })
      }
      .width('100%')
      .backgroundColor($r('app.color.surface_elevated'))
      .border({ width: { top: 1 }, color: $r('app.color.divider') })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.surface'))
  }

  @Builder
  private topBar() {
    Row() {
      Text('SpotTube')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.spotube_green'))

      Blank()

      Text('Expand')
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))
        .padding({ left: 12, right: 12, top: 6, bottom: 6 })
        .onClick(() => router.pushUrl({ url: 'pages/PlayerPage' }))

      Text('Sign out')
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))
        .padding({ left: 4, right: 4, top: 6, bottom: 6 })
        .onClick(() => this.signOut())
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 10, bottom: 10 })
    .backgroundColor($r('app.color.surface'))
  }

  private signOut(): void {
    // Cached stream URLs are worthless without a token, and they carry no value
    // to the next account either — drop both.
    this.player.stop();
    this.auth.logout();
    CacheService.getInstance().clear();
    router.replaceUrl({ url: 'pages/LoginPage' });
  }
}
