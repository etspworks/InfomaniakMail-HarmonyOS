import { inputMethod } from '@kit.IMEKit';
import { MAIL_API, MAIL_HOST, MailError } from '../../api/Api';
import { Folder, Message, Recipient, Thread, ThreadResult } from '../../api/Models';
import { impact } from '../../common/Haptics';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { iconTint } from '../../common/Tint';
import { Act, lastActionMessage, MailAction, messagesInFolder } from '../../data/Actions';
import { contactStore, MailContact } from '../../data/ContactStore';
import { Db } from '../../data/Db';
import { mailboxStore } from '../../data/MailboxStore';
import { appState } from '../../state/AppState';
import { mainState } from '../../state/MainState';
import { AvatarInfo, AvatarView } from '../components/Avatar';
import { SheetCard, SheetHeader } from '../components/Sheet';
import { FolderRow, folderRows } from '../main/MenuDrawer';
import { ThreadCell } from '../main/ThreadCell';
import { cellKey, EmptyStateView, folderName, PillButton } from '../main/ThreadListView';
import { folderIcon } from '../move/MoveView';
import { ActionRunner, ComposeIntent } from '../thread/ActionRunner';
import { ActionsPanelView, PanelActions } from '../thread/ActionsPanel';

/** SearchFilter of the iOS app, in SearchViewModel.filters order. */
const FILTERS: string[] = ['folder', 'read', 'unread', 'favorite', 'attachment'];

function filterTitle(f: string): string {
  switch (f) {
    case 'read':
      return Res.s('searchFilterRead');
    case 'unread':
      return Res.s('searchFilterUnread');
    case 'favorite':
      return Res.s('favoritesFolder');
    case 'attachment':
      return Res.s('searchFilterAttachment');
    default:
      return Res.s('searchFilterFolder');
  }
}

/** EmailChecker.validate */
function isEmail(s: string): boolean {
  return /^[^\s@"]+@[^\s@"]+\.[^\s@"]+$/.test(s);
}

/** SearchHistory of the mailbox (newest first). */
class SearchHistory {
  static load(): string[] {
    const raw = Db.kvGet(mailboxStore.mb, 'searchHistory');
    return raw ? JSON.parse(raw) as string[] : [];
  }

  static save(list: string[]): void {
    Db.kvSet(mailboxStore.mb, 'searchHistory', JSON.stringify(list));
  }
}

/** SearchFilterFolderCellSheetView: SearchableFolderListView titled "Search", "All folders" when one is chosen. */
@ComponentV2
struct SearchFolderSheet {
  @Param selectedId: string = '';
  @Event onPick: (id: string) => void = () => {
  };
  @Event onClose: () => void = () => {
  };
  @Local query: string = '';

  rows(): FolderRow[] {
    const q = this.query.trim().toLowerCase();
    const all = folderRows(true, true).concat(folderRows(false, true));
    if (!q) {
      return all;
    }
    return all.filter((r) => folderName(r.folder).toLowerCase().includes(q))
      .map((r) => new FolderRow(r.folder, 0, false));
  }

  @Builder
  allFoldersButton() {
    if (this.selectedId.length > 0) {
      PillButton({ text: Res.s('searchFilterFolder'), action: () => this.onPick('') })
    }
  }

  build() {
    Column() {
      SheetHeader({
        title: Res.s('searchFolderName'), onClose: () => this.onClose(), trailing: () => {
          this.allFoldersButton()
        }
      })
      Stack({ alignContent: Alignment.Bottom }) {
        List() {
          ForEach(this.rows(), (r: FolderRow) => {
            ListItem() {
              Row({ space: Pad.medium }) {
                Image(folderIcon(r.folder))
                  .width(24)
                  .height(24)
                  .attributeModifier(iconTint(folderIcon(r.folder), settings.primary()))
                Text(folderName(r.folder))
                  .attributeModifier(TS.body)
                  .layoutWeight(1)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                if (r.folder.id === this.selectedId) {
                  Image($r('app.media.check'))
                    .width(24)
                    .height(24)
                    .attributeModifier(iconTint($r('app.media.check'), settings.primary()))
                }
              }
              .width('100%')
              .height(48)
              .padding({ left: Pad.medium + r.level * 24, right: Pad.medium })
              .onClick(() => this.onPick(r.folder.id))
            }
          }, (r: FolderRow) => r.folder.id + r.level)
          ListItem() {
            Column()
              .height(100)
          }
        }
        .width('100%')
        .height('100%')
        .scrollBar(BarState.Off)
        Row() {
          Search({ value: this.query, placeholder: Res.s('searchAction') })
            .onChange((v: string) => this.query = v)
            .backgroundColor($r('app.color.backgroundColor'))
            .height(48)
            .borderRadius(24)
            .shadow({ radius: 16, color: '#1F000000', offsetY: 2 })
        }
        .width('100%')
        .padding({ left: Pad.large, right: Pad.large, bottom: appState.bottomInset + Pad.medium })
      }
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
  }
}

/** SearchView + SearchViewModel of the iOS app. */
@ComponentV2
export struct SearchView {
  @Param folderId: string = '';
  @Local value: string = '';
  @Local filters: string[] = [];
  @Local folderFilterId: string = '';
  @Local threads: Thread[] = [];
  @Local contacts: MailContact[] = [];
  @Local loading: boolean = false;
  @Local lastSearch: string | undefined = undefined;
  @Local history: string[] = [];
  @Local selecting: boolean = false;
  @Local selection: string[] = [];
  @Local pullRefreshing: boolean = false;
  @Local folderSheet: boolean = false;
  @Local panelOpen: boolean = false;
  @Local panel: PanelActions = new PanelActions();
  private panelThreads: Thread[] = [];
  private valueType: string = 'threadsAndContacts';
  private next: string | undefined = undefined;
  private debounce: number = -1;
  private generation: number = 0;
  private folderNames: Map<string, string> = new Map();
  private savedListThreads: Thread[] = [];
  private inputController: TextInputController = new TextInputController();

  aboutToAppear(): void {
    this.history = SearchHistory.load();
    this.savedListThreads = mainState.listThreads;
    const f = mailboxStore.folder(this.folderId);
    if (f && f.role !== 'INBOX') {
      // Set in init: no didSet, so no folder filter and no fetch yet.
      this.folderFilterId = f.id;
    }
  }

  aboutToDisappear(): void {
    clearTimeout(this.debounce);
    mainState.listThreads = this.savedListThreads;
  }

  // ---- SearchViewModel

  state(): string {
    if (this.filters.length === 0 && this.value.trim().length === 0) {
      return 'history';
    } else if (!this.loading &&
      this.lastSearch !== undefined &&
      this.threads.length === 0 &&
      this.contacts.length === 0) {
      return 'noResults';
    }
    return 'results';
  }

  onValue(v: string): void {
    this.value = v;
    clearTimeout(this.debounce);
    this.debounce = setTimeout(() => {
      if ((this.lastSearch ?? '').trim() === this.value.trim() && this.lastSearch !== undefined) {
        return;
      }
      this.lastSearch = this.value;
      this.valueType = 'threadsAndContacts';
      this.performSearch();
    }, 300);
  }

  updateContactSuggestion(): void {
    const list = contactStore.search(this.value, 1000);
    if (isEmail(this.value) && !list.some((c) => c.email.toLowerCase() === this.value.toLowerCase())) {
      list.push(new MailContact(this.value, '', '', false, 0));
    }
    this.contacts = list.slice(0, 5); // Constants.contactSuggestionLimit
  }

  performSearch(): void {
    if (this.valueType === 'threadsAndContacts') {
      this.updateContactSuggestion();
    } else {
      this.contacts = [];
    }
    this.generation++;
    this.loading = false;
    this.fetchThreads();
  }

  searchQuery(): string {
    const items: string[] = [];
    if (this.value.length > 0) {
      if (this.value.startsWith('"') && this.value.endsWith('"')) {
        this.valueType = 'contact';
      }
      if (this.valueType === 'contact') {
        items.push(`sfrom=${encodeURIComponent(this.value.replace(/"/g, ''))}`);
      } else {
        items.push(`scontains=${encodeURIComponent(this.value)}`);
      }
    }
    items.push(`severywhere=${this.filters.includes('folder') ? '0' : '1'}`);
    if (this.filters.includes('attachment')) {
      items.push('sattachments=yes');
    }
    return items.join('&');
  }

  filterParam(): string {
    if (this.filters.includes('read')) {
      return 'seen';
    } else if (this.filters.includes('unread')) {
      return 'unseen';
    } else if (this.filters.includes('favorite')) {
      return 'starred';
    }
    return '';
  }

  /** Thread.makeFromSearch: the folder tag of single-message threads; the search folder lists them by date. */
  private prepare(list: Thread[]): void {
    list.sort((a, b) => Date.parse(b.date) - Date.parse(a.date));
    list.forEach((t) => {
      if (t.messages.length !== 1) {
        return;
      }
      const f = t.snooze_state === 'snoozed' ? mailboxStore.folderWithRole('SNOOZED') :
        mailboxStore.folder(t.messages[0].folder_id);
      this.folderNames.set(t.uid, folderName(f));
      t.search_folder_name = folderName(f);
    });
  }

  async fetchThreads(): Promise<void> {
    if (this.loading) {
      return;
    }
    const gen = ++this.generation;
    this.loading = true;
    this.threads = [];
    let folder = mailboxStore.folder(this.folderId)?.id ?? this.folderId;
    if (this.filters.includes('folder')) {
      folder = this.folderFilterId;
    }
    try {
      const filter = this.filterParam();
      const url = `${MAIL_API}/mail/${mailboxStore.uuid}/folder/${folder}/message?offset=0&thread=on` +
        (filter ? `&filters=${filter}` : '') + '&with=emoji_reactions_per_message&' + this.searchQuery();
      const r = await mailboxStore.api().get<ThreadResult>(url);
      if (gen !== this.generation) {
        return;
      }
      const list = r.threads ?? [];
      mailboxStore.log(`search page ${list.length} threads, next ${r.resource_next ? 'yes' : 'no'}`);
      this.folderNames.clear();
      this.prepare(list);
      this.next = r.resource_next;
      this.threads = list;
    } catch (e) {
      if (gen !== this.generation) {
        return;
      }
      const err = e as MailError;
      appState.showSnack(err.localized ? err.localized() : Res.s('errorUnknown'));
    } finally {
      if (gen === this.generation) {
        this.loading = false;
        this.pullRefreshing = false;
      }
    }
  }

  async fetchNextPage(): Promise<void> {
    const resource = this.next;
    if (this.loading || !resource) {
      return;
    }
    const gen = this.generation;
    this.loading = true;
    try {
      const sep = resource.includes('?') ? '&' : '?';
      const r = await mailboxStore.api().get<ThreadResult>(`${MAIL_HOST}${resource}${sep}${this.searchQuery()}`);
      if (gen !== this.generation) {
        return;
      }
      const list = r.threads ?? [];
      this.prepare(list);
      this.next = r.resource_next;
      const known = new Set<string>(this.threads.map((t) => t.uid));
      const all = this.threads.concat(list.filter((t) => !known.has(t.uid)));
      all.sort((a, b) => Date.parse(b.date) - Date.parse(a.date));
      this.threads = all;
    } catch (e) {
      const err = e as MailError;
      appState.showSnack(err.localized ? err.localized() : Res.s('errorUnknown'));
    } finally {
      if (gen === this.generation) {
        this.loading = false;
      }
    }
  }

  addCurrentSearchTermToHistoryIfNeeded(): void {
    if (this.value.trim().length >= 3) {
      const v = this.value;
      this.history = [v].concat(this.history.filter((h) => h !== v));
      SearchHistory.save(this.history);
    }
  }

  deleteHistory(item: string): void {
    this.history = this.history.filter((h) => h !== item);
    SearchHistory.save(this.history);
  }

  searchFilter(f: string): void {
    this.threads = [];
    if (this.filters.includes(f)) {
      this.filters = this.filters.filter((x) => x !== f);
    } else {
      this.valueType = 'threads';
      let next = this.filters.concat([f]);
      if (f === 'read') {
        next = next.filter((x) => x !== 'unread' && x !== 'favorite');
      } else if (f === 'unread') {
        next = next.filter((x) => x !== 'read' && x !== 'favorite');
      } else if (f === 'favorite') {
        next = next.filter((x) => x !== 'read' && x !== 'unread');
      }
      this.filters = next;
    }
    this.performSearch();
  }

  setFolderFilter(id: string): void {
    this.folderSheet = false;
    this.folderFilterId = id;
    this.threads = [];
    if (id.length === 0) {
      this.filters = this.filters.filter((x) => x !== 'folder');
    } else if (!this.filters.includes('folder')) {
      this.filters = this.filters.concat(['folder']);
    }
    this.generation++;
    this.loading = false;
    this.fetchThreads();
  }

  clearSearch(): void {
    this.valueType = 'threadsAndContacts';
    this.onValue('');
    this.threads = [];
    this.contacts = [];
    this.loading = false;
  }

  submit(): void {
    this.addCurrentSearchTermToHistoryIfNeeded();
    this.valueType = 'threads';
    this.performSearch();
  }

  resignFocus(): void {
    this.getUIContext().getFocusController().clearFocus();
    inputMethod.getController().hideTextInput().catch(() => {
    });
  }

  close(): void {
    this.resignFocus();
    mainState.stack.pop();
  }

  // ---- multiple selection (MultipleSelectionViewModel(fromSearch: true))

  toggleSelect(t: Thread): void {
    if (!this.selecting) {
      impact();
      this.resignFocus();
    }
    this.selection = this.selection.includes(t.uid) ? this.selection.filter((u) => u !== t.uid) :
      this.selection.concat([t.uid]);
    this.selecting = this.selection.length > 0;
  }

  endSelection(): void {
    this.selecting = false;
    this.selection = [];
  }

  selectedThreads(): Thread[] {
    return this.threads.filter((t) => this.selection.includes(t.uid));
  }

  selectedMessages(): Message[] {
    const out: Message[] = [];
    this.selectedThreads().forEach((t) => t.messages.forEach((m) => out.push(m)));
    return out;
  }

  /** ActionsProvider.actionsFor(origin: .multipleSelection(originFolder: searchFolder)) */
  selectionActions(): MailAction[] {
    const messages = this.selectedMessages();
    const last = this.selectedThreads()
      .map((t) => lastActionMessage(messagesInFolder(t)) ?? t.messages[t.messages.length - 1]);
    const read = messages.some((m) => !m.seen) ? Act.markAsRead : Act.markAsUnread;
    const star = last.length > 0 && last.every((m) => m.flagged) ? Act.unstar : Act.star;
    return [read, Act.archive, star, Act.delete];
  }

  /** refreshSearchIfNeeded: moved/archive/delete reload the results; the others update the rows. */
  afterAction(a: MailAction, threads: Thread[]): void {
    if (a.id === 'archive' || a.id === 'delete' || a.id === 'move' || a.id === 'openMovePanel' || a.id === 'spam' ||
      a.id === 'moveToInbox') {
      setTimeout(() => {
        this.generation++;
        this.loading = false;
        this.fetchThreads();
      }, 500);
    } else {
      this.threads = this.threads.slice();
    }
  }

  runSelection(a: MailAction): void {
    const threads = this.selectedThreads();
    const messages = this.selectedMessages();
    this.endSelection();
    ActionRunner.run(a, threads, messages, undefined, false).then(() => this.afterAction(a, threads));
  }

  openSelectionPanel(): void {
    this.panelThreads = this.selectedThreads();
    this.panel = PanelActions.forMessages(
      this.selectedMessages(),
      this.panelThreads,
      undefined,
      'threadList',
      false,
      false
    );
    this.panelOpen = true;
  }

  // ---- views

  @Builder
  roundButton(icon: Resource, label: string, action: () => void) {
    Button({ type: ButtonType.Circle }) {
      Image(icon)
        .width(24)
        .height(24)
        .attributeModifier(iconTint(icon, $r('app.color.textPrimaryColor')))
    }
    .width(44)
    .height(44)
    .backgroundColor($r('app.color.backgroundColor'))
    .shadow({ radius: 8, color: '#14000000', offsetY: 2 })
    .accessibilityText(label)
    .onClick(action)
  }

  /** SearchTextField */
  @Builder
  searchField() {
    Row({ space: Pad.mini }) {
      Image($r('app.media.search'))
        .width(20)
        .height(20)
        .attributeModifier(iconTint($r('app.media.search'), $r('app.color.textTertiaryColor')))
        .accessibilityText(Res.s('searchAction'))
        .onClick(() => this.submit())
      TextInput({ text: this.value, placeholder: Res.s('searchFieldPlaceholder'), controller: this.inputController })
        .layoutWeight(1)
        .height(44)
        .padding(0)
        .fontSize(17)
        .placeholderColor($r('app.color.textTertiaryColor'))
        .placeholderFont({ size: 17 })
        .fontColor($r('app.color.textPrimaryColor'))
        .backgroundColor(Color.Transparent)
        .caretColor(settings.primary())
        .enterKeyType(EnterKeyType.Search)
        .enableAutoFill(false)
        .defaultFocus(true)
        .onChange((v: string) => this.onValue(v))
        .onSubmit(() => this.submit())
      Image($r('app.media.remove'))
        .width(20)
        .height(20)
        .attributeModifier(iconTint($r('app.media.remove'), $r('app.color.textTertiaryColor')))
        .opacity(this.value.length === 0 ? 0 : 1)
        .enabled(this.value.length > 0)
        .accessibilityText(Res.s('actionDelete'))
        .onClick(() => this.clearSearch())
    }
    .layoutWeight(1)
    .height(44)
    .padding({ left: Pad.small, right: Pad.small })
    .borderRadius(27)
    .backgroundColor($r('app.color.textFieldColor'))
  }

  @Builder
  topBar() {
    Row({ space: Pad.medium }) {
      if (this.selecting) {
        PillButton({ text: Res.s('buttonCancel'), action: () => this.endSelection() })
        Text(Res.p('multipleSelectionCount', this.selection.length, this.selection.length))
          .attributeModifier(TS.header2)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
        PillButton({
          text: this.selection.length === this.threads.length ? Res.s('buttonUnselectAll') : Res.s('buttonSelectAll'),
          action: () => {
            if (this.selection.length === this.threads.length) {
              this.endSelection();
            } else {
              this.selection = this.threads.map((t) => t.uid);
            }
          }
        })
      } else {
        this.roundButton($r('app.media.close'), Res.s('contentDescriptionButtonBack'), () => this.close())
        this.searchField()
        // The field is the centred principal item of the iOS toolbar.
        Blank()
          .width(44)
      }
    }
    .width('100%')
    .height(56)
    .padding({ left: Pad.medium, right: Pad.medium })
    .margin({ top: appState.topInset })
  }

  /** FilterCellModifier */
  @Builder
  chip(title: string, selected: boolean, action: () => void) {
    Row({ space: Pad.mini }) {
      if (selected) {
        Image($r('app.media.check'))
          .width(16)
          .height(16)
          .attributeModifier(iconTint($r('app.media.check'), settings.onAccent()))
          .accessibilityText(Res.s('contentDescriptionSelectedItem'))
      }
      Text(title)
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(selected ? settings.onAccent() : settings.primary())
    }
    .padding({ left: Pad.mini, right: Pad.mini, top: Pad.micro, bottom: Pad.micro })
    .borderRadius(30)
    .border({ width: 1, color: settings.primary(), radius: 30 })
    .backgroundColor(selected ? settings.primary() : $r('app.color.backgroundColor'))
    .accessibilityDescription(Res.s('contentDescriptionButtonFilterSearch'))
    .accessibilitySelected(selected)
    .onClick(action)
  }

  @Builder
  filterHeader() {
    Scroll() {
      Row({ space: Pad.mini }) {
        ForEach(FILTERS, (f: string) => {
          if (f === 'folder') {
            this.chip(this.folderFilterId ? folderName(mailboxStore.folder(this.folderFilterId)) : filterTitle(f),
              this.folderFilterId.length > 0, () => {
                this.resignFocus();
                this.folderSheet = true;
              })
          } else {
            this.chip(filterTitle(f), this.filters.includes(f), () => this.searchFilter(f))
          }
        }, (f: string) => `${f}_${this.filters.includes(f)}_${this.folderFilterId}`)
      }
      .padding(Pad.medium)
    }
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
    .width('100%')
  }

  @Builder
  sectionTitle(text: string) {
    Text(text)
      .attributeModifier(TS.bodySmallSecondary)
      .width('100%')
      .padding({ left: Pad.medium, right: Pad.medium, top: Pad.medium, bottom: Pad.mini })
      .backgroundColor($r('app.color.backgroundColor'))
  }

  @Builder
  historyRow(item: string) {
    Row({ space: Pad.medium }) {
      Image($r('app.media.clock'))
        .width(24)
        .height(24)
        .attributeModifier(iconTint($r('app.media.clock'), settings.primary()))
      Text(item)
        .attributeModifier(TS.bodyMedium)
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Image($r('app.media.close'))
        .width(16)
        .height(16)
        .attributeModifier(iconTint($r('app.media.close'), $r('app.color.textSecondaryColor')))
        .hitTestBehavior(HitTestMode.Block)
        .responseRegion({ x: -14, y: -14, width: 44, height: 44 })
        .accessibilityText(Res.s('contentDescriptionButtonDeleteHistory'))
        .onClick(() => this.deleteHistory(item))
    }
    .width('100%')
    .padding(Pad.medium)
    .onClick(() => {
      this.resignFocus();
      this.onValue(item);
      this.generation++;
      this.loading = false;
      this.fetchThreads();
    })
  }

  /** RecipientCell */
  @Builder
  contactRow(c: MailContact) {
    Row({ space: Pad.mini }) {
      AvatarView({ info: AvatarInfo.forRecipient({ email: c.email, name: c.name } as Recipient), dim: 40 })
      Column() {
        if (c.name && c.name !== c.email) {
          Text(c.name)
            .attributeModifier(TS.bodyMedium)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        Text(c.email)
          .attributeModifier(c.name && c.name !== c.email ? TS.bodySecondary : TS.bodyMedium)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .width('100%')
    // threadDensity.cellVerticalPadding, leading mini + UnreadIndicatorView.size + mini
    .padding({
      left: Pad.mini + 8 + Pad.mini, right: Pad.medium, top: settings.threadDensity === 'compact' ? 10 : 12,
      bottom: settings.threadDensity === 'compact' ? 10 : 12
    })
    .onClick(() => {
      this.addCurrentSearchTermToHistoryIfNeeded();
      this.resignFocus();
      // searchThreadsForContact
      this.valueType = 'contact';
      this.onValue(`"${c.email}"`);
    })
  }

  @Builder
  list() {
    List() {
      if (!this.selecting && this.state() === 'history') {
        if (this.history.length === 0) {
          ListItem() {
            // SearchNoHistoryView
            Text(Res.s('emptyStateHistoryDescription'))
              .attributeModifier(TS.bodySmallSecondary)
              .width('100%')
              .padding(Pad.medium)
          }
        } else {
          ListItemGroup({ header: this.sectionTitle(Res.s('recentSearchesTitle')) }) {
            ForEach(this.history, (h: string) => {
              ListItem() {
                this.historyRow(h)
              }
            }, (h: string) => h)
          }
        }
      }
      if (!this.selecting && this.state() === 'results' && this.contacts.length > 0) {
        ListItemGroup({ header: this.sectionTitle(Res.s('contactsSearch')) }) {
          ForEach(this.contacts, (c: MailContact) => {
            ListItem() {
              this.contactRow(c)
            }
          }, (c: MailContact) => c.email)
        }
      }
      if (this.state() === 'results') {
        if (this.threads.length > 0) {
          ListItemGroup({ header: this.sectionTitle(Res.s('searchAllMessages')) }) {
            ForEach(this.threads, (t: Thread, i: number) => {
              ListItem() {
                ThreadCell({
                  thread: t,
                  role: '',
                  density: settings.threadDensity,
                  selectionEnabled: this.selecting,
                  selected: this.selection.includes(t.uid),
                  folderName: this.folderNames.get(t.uid) ?? '',
                  onAvatar: () => this.toggleSelect(t)
                })
              }
              .backgroundColor(this.selection.includes(t.uid) ? $r('app.color.backgroundCardSelectedColor') :
                $r('app.color.backgroundColor'))
              .onAppear(() => {
                // loadNextPageIfNeeded: the last item
                if (i === this.threads.length - 1) {
                  this.fetchNextPage();
                }
              })
              .onClick(() => {
                if (this.selecting) {
                  this.toggleSelect(t);
                } else if (t.messages.length === 1 && t.messages[0].is_draft) {
                  ActionRunner.openCompose(ComposeIntent.of('edit', t.messages[0]));
                } else {
                  this.resignFocus();
                  this.addCurrentSearchTermToHistoryIfNeeded();
                  mainState.listThreads = []; // always back to the search after an action
                  mainState.openThread(t);
                }
              })
            }, (t: Thread) => cellKey(t))
          }
        }
        if (this.loading) {
          ListItem() {
            Row() {
              LoadingProgress()
                .width(32)
                .height(32)
            }
            .width('100%')
            .justifyContent(FlexAlign.Center)
            .padding(Pad.mini)
          }
        }
      }
      ListItem() {
        Column()
          .height(this.selecting ? 100 : 24)
      }
    }
    .width('100%')
    .height('100%')
    .sticky(StickyStyle.None)
    .scrollBar(BarState.Off)
    .contentStartOffset(14) // the plain List section spacing of iOS
    .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
    .onScrollStart(() => this.resignFocus())
  }

  @Builder
  selectionBar() {
    Row() {
      Row() {
        ForEach(this.selectionActions(), (a: MailAction) => {
          Column() {
            Image(a.icon)
              .width(24)
              .height(24)
              .attributeModifier(iconTint(a.icon, $r('app.color.textPrimaryColor')))
          }
          .width(52)
          .height(56)
          .justifyContent(FlexAlign.Center)
          .accessibilityText(a.title)
          .onClick(() => this.runSelection(a))
        }, (a: MailAction) => a.id)
      }
      .padding({ left: Pad.mini, right: Pad.mini })
      .height(56)
      .borderRadius(28)
      .backgroundColor($r('app.color.backgroundColor'))
      .shadow({ radius: 12, color: '#1F000000', offsetY: 2 })
      Blank()
      Stack() {
        Image($r('app.media.plus_actions'))
          .width(24)
          .height(24)
          .attributeModifier(iconTint($r('app.media.plus_actions'), $r('app.color.textPrimaryColor')))
      }
      .width(56)
      .height(56)
      .borderRadius(28)
      .backgroundColor($r('app.color.backgroundColor'))
      .shadow({ radius: 12, color: '#1F000000', offsetY: 2 })
      .accessibilityText(Res.s('buttonMore'))
      .onClick(() => this.openSelectionPanel())
    }
    .width('100%')
    .padding({ left: Pad.medium + 8, right: Pad.medium + 8, bottom: appState.bottomInset + Pad.mini, top: Pad.mini })
    .enabled(this.selection.length > 0)
    .opacity(this.selection.length > 0 ? 1 : 0.4)
  }

  @Builder
  panelSheet() {
    Scroll() {
      ActionsPanelView({
        actions: this.panel,
        canSend: mailboxStore.mailbox?.permissions?.can_send_emails !== false,
        onAction: (a: MailAction) => {
          this.panelOpen = false;
          const threads = this.panelThreads;
          const messages: Message[] = [];
          threads.forEach((t) => t.messages.forEach((m) => messages.push(m)));
          this.endSelection();
          setTimeout(() => {
            ActionRunner.run(a, threads, messages, undefined, false).then(() => this.afterAction(a, threads));
          }, 250);
        }
      })
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
  }

  @Builder
  folderSheetContent() {
    SearchFolderSheet({
      selectedId: this.folderFilterId,
      onPick: (id: string) => this.setFolderFilter(id),
      onClose: () => this.folderSheet = false
    })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Bottom }) {
        Column() {
          this.topBar()
          if (!this.selecting) {
            this.filterHeader()
          }
          if (this.state() === 'noResults') {
            EmptyStateView({
              image: settings.accentColor === 'blue' ? $r('app.media.empty_state_search_blue') :
                $r('app.media.empty_state_search_pink'),
              title: Res.s('emptyStateSearchTitle'),
              text: Res.s('emptyStateSearchDescription'),
              fabPadding: false
            })
              .layoutWeight(1)
          } else {
            Refresh({ refreshing: $$this.pullRefreshing }) {
              this.list()
            }
            .onRefreshing(() => {
              this.endSelection();
              this.generation++;
              this.loading = false;
              this.fetchThreads();
            })
            .layoutWeight(1)
          }
        }
        .width('100%')
        .height('100%')
        // One sheet per component: the folder list sits on the column, the actions panel on the stack.
        .bindSheet($$this.folderSheet, this.folderSheetContent(), {
          height: SheetSize.LARGE,
          showClose: false,
          dragBar: false,
          backgroundColor: $r('app.color.backgroundColor')
        })
        if (this.selecting) {
          this.selectionBar()
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.backgroundColor'))
      .bindSheet($$this.panelOpen, this.panelSheet(), {
        detents: [SheetSize.MEDIUM, SheetSize.LARGE],
        showClose: false,
        dragBar: true,
        backgroundColor: $r('app.color.backgroundSecondaryColor')
      })
    }
    .hideTitleBar(true)
    .systemTransition(NavigationSystemTransitionType.FADE)
    .onShown(() => {
      // Rows follow what changed in the thread view (read, star...).
      this.threads = this.threads.slice();
    })
    .onBackPressed(() => {
      if (this.selecting) {
        this.endSelection();
        return true;
      }
      this.close();
      return true;
    })
  }
}
