import { Res } from '../../common/Res';
import { Prefs } from '../../common/Prefs';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { iconTint } from '../../common/Tint';
import { Recipient } from '../../api/Models';
import { mailboxStore } from '../../data/MailboxStore';
import { ReactionAuthorUI, UIReaction } from '../../data/Reactions';
import { AvatarInfo, AvatarView } from '../components/Avatar';

// MARK: - Emoji data (ElegantEmojiPicker "Emoji Unicode 17.0.json", up to Unicode 15.0)

interface EmojiEntry {
  e: string;
  c: number;
  k: string;
}

const CATEGORY_KEYS: string[] = [
  'emojiPickerCategorySmileysAndEmotion',
  'emojiPickerCategoryPeopleAndBody',
  'emojiPickerCategoryAnimalsAndNature',
  'emojiPickerCategoryFoodAndDrink',
  'emojiPickerCategoryTravelAndPlaces',
  'emojiPickerCategoryActivities',
  'emojiPickerCategoryObjects',
  'emojiPickerCategorySymbols',
  'emojiPickerCategoryFlags'
];
/** EmojiCategory.image (SF Symbols) -> HarmonyOS system symbols; index 0 = recently used. */
const CATEGORY_SYMBOLS: Resource[] = [
  $r('sys.symbol.clock'),
  $r('sys.symbol.face_smiling'),
  $r('sys.symbol.hand_thumbsup'),
  $r('sys.symbol.pawprint'),
  $r('sys.symbol.fork_knife'),
  $r('sys.symbol.car'),
  $r('sys.symbol.basketball'),
  $r('sys.symbol.lightbulb'),
  $r('sys.symbol.character'),
  $r('sys.symbol.flag')
];
const COLUMNS = 7;
const RECENT_KEY = 'recentEmojis';

let emojiCache: EmojiEntry[] | undefined = undefined;

function allEmojis(): EmojiEntry[] {
  if (!emojiCache) {
    try {
      emojiCache = JSON.parse(Res.raw('emoji/emoji.json')) as EmojiEntry[];
    } catch (e) {
      emojiCache = [];
    }
  }
  return emojiCache;
}

function recentEmojis(): string[] {
  try {
    return JSON.parse(Prefs.str(RECENT_KEY, '[]')) as string[];
  } catch (e) {
    return [];
  }
}

function rememberEmoji(e: string): void {
  const list = [e].concat(recentEmojis().filter((x) => x !== e)).slice(0, COLUMNS * 3);
  Prefs.set(RECENT_KEY, JSON.stringify(list));
}

/** A row of the picker list: a section title or up to 7 emojis. */
class PickerRow {
  key: string = '';
  title: string = '';
  emojis: string[] = [];
  category: number = 0;
}

class PickerSource implements IDataSource {
  rows: PickerRow[] = [];
  private listeners: DataChangeListener[] = [];

  totalCount(): number {
    return this.rows.length;
  }

  getData(index: number): PickerRow {
    return this.rows[index];
  }

  registerDataChangeListener(l: DataChangeListener): void {
    if (!this.listeners.includes(l)) {
      this.listeners.push(l);
    }
  }

  unregisterDataChangeListener(l: DataChangeListener): void {
    this.listeners = this.listeners.filter((x) => x !== l);
  }

  set(rows: PickerRow[]): void {
    this.rows = rows;
    this.listeners.forEach((l) => l.onDataReloaded());
  }
}

function sectionRows(title: string, category: number, emojis: string[], out: PickerRow[]): void {
  const t = new PickerRow();
  t.key = `t_${category}_${title}`;
  t.title = title;
  t.category = category;
  out.push(t);
  for (let i = 0; i < emojis.length; i += COLUMNS) {
    const r = new PickerRow();
    r.emojis = emojis.slice(i, i + COLUMNS);
    r.key = `r_${category}_${i}_${r.emojis.join('')}`;
    r.category = category;
    out.push(r);
  }
}

/** ElegantEmojiPickerView as configured by EmojiPickerViewModifier (search, sections, category bar, no random/reset). */
@ComponentV2
export struct EmojiPicker {
  @Event onPick: (emoji: string) => void = () => {
  };
  @Local query: string = '';
  @Local category: number = 1;
  @Local empty: boolean = false;
  private source: PickerSource = new PickerSource();
  private scroller: ListScroller = new ListScroller();
  private headerIndex: number[] = [];

  aboutToAppear(): void {
    this.rebuild();
  }

  rebuild(): void {
    const rows: PickerRow[] = [];
    this.headerIndex = [];
    const q = this.query.trim().toLowerCase();
    if (q) {
      const found = allEmojis().filter((x) => x.k.toLowerCase().includes(q)).map((x) => x.e);
      this.empty = found.length === 0;
      if (found.length > 0) {
        sectionRows(Res.s('emojiPickerResultsTitle'), -1, found, rows);
      }
    } else {
      this.empty = false;
      const recent = recentEmojis();
      for (let c = 0; c <= CATEGORY_KEYS.length; c++) {
        this.headerIndex.push(rows.length);
        if (c === 0) {
          if (recent.length > 0) {
            sectionRows(Res.s('emojiPickerCategoryRecentlyUsed'), 0, recent, rows);
          }
        } else {
          sectionRows(Res.s(CATEGORY_KEYS[c - 1]), c, allEmojis().filter((x) => x.c === c - 1).map((x) => x.e), rows);
        }
      }
    }
    this.source.set(rows);
  }

  pick(e: string): void {
    rememberEmoji(e);
    this.onPick(e);
  }

  @Builder
  categoryBar() {
    Row() {
      ForEach(CATEGORY_SYMBOLS, (s: Resource, i: number) => {
        if (i > 0 || recentEmojis().length > 0) {
          SymbolGlyph(s)
            .fontSize(18)
            .fontColor([this.category === i ? $r('app.color.textPrimaryColor') : $r('app.color.textSecondaryColor')])
            .layoutWeight(1)
            .padding({ top: Pad.mini, bottom: Pad.mini })
            .onClick(() => {
              this.category = i;
              this.scroller.scrollToIndex(this.headerIndex[i] ?? 0);
            })
        }
      }, (s: Resource, i: number) => `${i}`)
    }
    .padding({ left: Pad.mini, right: Pad.mini })
    .backgroundColor($r('app.color.backgroundSecondaryColor'))
    .borderRadius(24)
    .shadow({ radius: 8, color: '#22000000' })
    .margin({ left: Pad.medium, right: Pad.medium, bottom: Pad.medium })
  }

  build() {
    Column() {
      Search({ value: this.query, placeholder: Res.s('searchAction') })
        .margin({ left: Pad.medium, right: Pad.medium, top: Pad.mini, bottom: Pad.mini })
        .onChange((v: string) => {
          this.query = v;
          this.rebuild();
        })
      Stack({ alignContent: Alignment.Bottom }) {
        if (this.empty) {
          Column() {
            Text(Res.s('emptyStateSearchTitle'))
              .attributeModifier(TS.bodySecondary)
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
        } else {
          List({ scroller: this.scroller }) {
            LazyForEach(this.source, (r: PickerRow) => {
              ListItem() {
                if (r.title) {
                  Text(r.title)
                    .fontSize(16)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.textPrimaryColor'))
                    .width('100%')
                    .padding({ left: Pad.medium, right: Pad.medium, top: Pad.small, bottom: Pad.mini })
                } else {
                  Row() {
                    ForEach(r.emojis, (e: string) => {
                      Text(e)
                        .fontSize(30)
                        .textAlign(TextAlign.Center)
                        .width(`${100 / COLUMNS}%`)
                        .padding({ top: 6, bottom: 6 })
                        .onClick(() => this.pick(e))
                    }, (e: string) => e)
                  }
                  .width('100%')
                  .padding({ left: Pad.mini, right: Pad.mini })
                }
              }
            }, (r: PickerRow) => r.key)
            ListItem() {
              Column()
                .height(80)
            }
          }
          .width('100%')
          .height('100%')
          .cachedCount(6)
          .scrollBar(BarState.Off)
          .onScrollIndex((first: number) => {
            if (this.query) {
              return;
            }
            let c = 0;
            this.headerIndex.forEach((h, i) => {
              if (first >= h) {
                c = i;
              }
            });
            this.category = c;
          })
        }
        if (!this.query) {
          this.categoryBar()
        }
      }
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.backgroundColor'))
  }
}

// MARK: - Reactions list (ReactionsListView)

/** ReactionButton + ReactionButtonStyle */
@ComponentV2
struct ReactionChip {
  @Param reaction: UIReaction = new UIReaction();
  @Param canTap: boolean = true;
  @Event onTap: () => void = () => {
  };
  @Event onLong: () => void = () => {
  };

  build() {
    Row({ space: 2 }) {
      Text(this.reaction.emoji)
        .fontSize(16)
      Text(`${this.reaction.authors.length}`)
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.reaction.hasUserReacted ? settings.primary() : $r('app.color.textPrimaryColor'))
        .fontFeature('"tnum" on')
    }
    .padding({ left: Pad.small, right: Pad.small, top: Pad.micro, bottom: Pad.micro })
    .constraintSize({ minHeight: 32 })
    .backgroundColor(this.reaction.hasUserReacted ? settings.secondary() : $r('app.color.hoverMenuBackground'))
    .border({
      width: 1, color: this.reaction.hasUserReacted ? settings.primary() : $r('app.color.hoverMenuBackground'),
      radius: 16
    })
    .enabled(this.canTap)
    .gesture(GestureGroup(GestureMode.Exclusive,
      LongPressGesture().onAction(() => this.onLong()),
      TapGesture().onAction(() => this.onTap())))
  }
}

@ComponentV2
export struct ReactionsListView {
  @Param reactions: UIReaction[] = [];
  @Param pickerDisabled: boolean = false;
  @Event onAdd: (emoji: string) => void = () => {
  };
  @Event onDisabledPicker: () => void = () => {
  };
  @Local pickerOpen: boolean = false;
  @Local detailsOpen: boolean = false;
  @Local detailsSelection: string = '';

  get canSend(): boolean {
    return mailboxStore.mailbox?.permissions?.can_send_emails !== false;
  }

  @Builder
  pickerSheet() {
    EmojiPicker({
      onPick: (e: string) => {
        this.pickerOpen = false;
        this.onAdd(e);
      }
    })
  }

  @Builder
  detailsSheet() {
    ReactionsDetailsView({ reactions: this.reactions, initialSelection: this.detailsSelection })
  }

  build() {
    Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
      ForEach(this.reactions, (r: UIReaction) => {
        ReactionChip({
          reaction: r,
          canTap: this.canSend,
          onTap: () => this.onAdd(r.emoji),
          onLong: () => {
            this.detailsSelection = r.emoji;
            this.detailsOpen = true;
          }
        })
          .margin({ right: Pad.mini, bottom: Pad.mini })
      }, (r: UIReaction) => `${r.emoji}_${r.authors.length}_${r.hasUserReacted}`)
      Stack() {
        Image($r('app.media.face_slightly_smiling_circle_plus'))
          .width(24)
          .height(24)
          .attributeModifier(iconTint($r('app.media.face_slightly_smiling_circle_plus'),
            this.pickerDisabled ? $r('app.color.textTertiaryColor') : settings.primary()))
      }
      .padding(Pad.micro)
      .margin({ bottom: Pad.mini })
      .accessibilityText(Res.s('buttonAddReaction'))
      .onClick(() => {
        if (!this.canSend) {
          // snackbarAdminDisabledMessageSending is shown by the owner (no appState import cycle here).
          this.onDisabledPicker();
          return;
        }
        if (this.pickerDisabled) {
          this.onDisabledPicker();
          return;
        }
        this.pickerOpen = true;
      })
      .bindSheet(this.pickerOpen, this.pickerSheet(), {
        detents: [SheetSize.MEDIUM, SheetSize.LARGE],
        dragBar: true,
        showClose: false,
        backgroundColor: $r('app.color.backgroundColor'),
        onDisappear: () => this.pickerOpen = false
      })
    }
    .width('100%')
    .padding({ left: Pad.medium, right: Pad.medium, top: Pad.mini })
    .bindSheet(this.detailsOpen, this.detailsSheet(), {
      detents: [SheetSize.MEDIUM, SheetSize.LARGE],
      dragBar: true,
      showClose: false,
      backgroundColor: $r('app.color.backgroundColor'),
      onDisappear: () => this.detailsOpen = false
    })
  }
}

// MARK: - Details (ReactionsDetailsView)

@ComponentV2
struct ReactionsList {
  @Param reactions: UIReaction[] = [];

  build() {
    List() {
      ForEach(this.reactions, (r: UIReaction) => {
        ForEach(r.authors, (a: ReactionAuthorUI, i: number) => {
          ListItem() {
            Row({ space: Pad.mini }) {
              AvatarView({ info: AvatarInfo.forRecipient(a.recipient, a.bimi), dim: 32 })
              Column() {
                Text(a.recipient.name ? a.recipient.name : a.recipient.email)
                  .attributeModifier(TS.bodyMedium)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                if (a.recipient.name && a.recipient.name !== a.recipient.email) {
                  Text(a.recipient.email)
                    .attributeModifier(TS.bodySecondary)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
              Text(r.emoji)
                .fontSize(24)
            }
            .padding({ left: Pad.medium, right: Pad.medium, top: Pad.mini, bottom: Pad.mini })
          }
        }, (a: ReactionAuthorUI, i: number) => `${r.emoji}_${i}_${a.recipient.email}`)
      }, (r: UIReaction) => r.emoji)
    }
    .width('100%')
    .height('100%')
    .padding({ top: Pad.mini, bottom: Pad.mini })
  }
}

@ComponentV2
export struct ReactionsDetailsView {
  @Param reactions: UIReaction[] = [];
  @Param initialSelection: string = '';
  @Local index: number = 0;
  private controller: TabsController = new TabsController();
  private barScroller: Scroller = new Scroller();

  aboutToAppear(): void {
    const i = this.reactions.findIndex((r) => r.emoji === this.initialSelection);
    this.index = i >= 0 ? i + 1 : 0;
  }

  labels(): string[] {
    return [Res.s('buttonAllReactions')].concat(this.reactions.map((r) => `${r.emoji} ${r.authors.length}`));
  }

  /** ReactionsDetailsButton: medium label, min width 56, a 2 vp accent capsule under the selection. */
  @Builder
  tabButton(label: string, i: number) {
    Text(label)
      .attributeModifier(TS.bodyMedium)
      .textAlign(TextAlign.Center)
      .constraintSize({ minWidth: 56 })
      .padding({ left: Pad.small, right: Pad.small, top: Pad.mini, bottom: Pad.mini })
      .border({ width: { bottom: 2 }, color: { bottom: this.index === i ? settings.primary() : Color.Transparent } })
      .id(`reaction_tab_${i}`)
      .onClick(() => {
        this.index = i;
        this.controller.changeIndex(i);
      })
  }

  build() {
    Column() {
      Text(Res.s('reactionsTitle'))
        .attributeModifier(TS.bodyMedium)
        .padding({ top: Pad.large, bottom: Pad.medium })
      // ReactionsDetailsButtonsView: scrolling buttons over a 1 vp elements line.
      Stack({ alignContent: Alignment.Bottom }) {
        Column()
          .height(1)
          .width('100%')
          .backgroundColor($r('app.color.elementsColor'))
        Scroll(this.barScroller) {
          Row() {
            ForEach(this.labels(), (l: string, i: number) => {
              this.tabButton(l, i)
            }, (l: string, i: number) => `${i}_${l}`)
          }
          .padding({ left: Pad.micro, right: Pad.micro })
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.None)
        .width('100%')
        .align(Alignment.Start)
      }
      .width('100%')
      Tabs({ index: this.index, controller: this.controller }) {
        TabContent() {
          ReactionsList({ reactions: this.reactions })
        }
        ForEach(this.reactions, (r: UIReaction) => {
          TabContent() {
            ReactionsList({ reactions: [r] })
          }
        }, (r: UIReaction) => r.emoji)
      }
      .barHeight(0)
      .onChange((i: number) => this.index = i)
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
  }
}
