import { Res } from '../../common/Res';
import { Pad, TS } from '../../common/Styles';
import { iconTint } from '../../common/Tint';
import { appState } from '../../state/AppState';
import { mainState } from '../../state/MainState';
import {
  AI_PROMPT_EXAMPLES, AI_REGENERATE, AI_SHORTCUT_GROUPS, AIModel, aiErrorText, AIShortcut
} from '../../data/AIModel';
import { EuriaOrb } from '../components/EuriaOrb';
import { SheetCard } from '../components/Sheet';
import { TopBarButton } from '../main/ThreadListView';
import { Dialogs } from '../components/Dialogs';

/** What the composer does with an accepted proposition (DraftContentManager.replaceContent). */
export class AIInsertHandler {
  /** DraftContentDiffHelper.userBodyContainsUserEdition */
  bodyHasUserEdition: () => Promise<boolean> = async () => false;
  replaceContent: (subject: string | undefined, body: string) => void = () => {
  };
}

export class AIPropositionRequest {
  model: AIModel;
  handler: AIInsertHandler;

  constructor(model: AIModel, handler: AIInsertHandler) {
    this.model = model;
    this.handler = handler;
  }
}

/** EuriaAnimationView + the "Euria" title (AIHeaderView). */
@ComponentV2
export struct AIHeaderView {
  build() {
    Row({ space: Pad.mini }) {
      EuriaOrb({ dim: 24 })
      Text(Res.s('aiPromptTitle'))
        .attributeModifier(TS.header2)
    }
  }
}

/** DiscoveryItem.aiDiscovery illustration (discoveryIllustrationEuria.lottie): the orb on its card. */
@ComponentV2
export struct EuriaDiscoveryIllustration {
  @Local w: number = 300;

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Image($r('app.media.euria_discovery_card'))
        .width('100%')
        .aspectRatio(1125 / 215)
        .objectFit(ImageFit.Fill)
      EuriaOrb({ dim: this.w * 120 / 1125 })
        .position({
          x: this.w * 87.22 / 1125 - this.w * 120 / 1125 / 2,
          y: this.w * 107.5 / 1125 - this.w * 120 / 1125 / 2
        })
    }
    .width('100%')
    .aspectRatio(1125 / 215)
    .onAreaChange((o: Area, n: Area) => this.w = n.width as number)
    .accessibilityLevel('no')
  }
}

/** AIPromptView: the request field shown in a 232 pt sheet. */
@ComponentV2
export struct AIPromptView {
  @Param model: AIModel | undefined = undefined;
  /** Keyboard height (vp) the sheet grew by. */
  @Param bottomInset: number = 0;
  @Event onDismiss: () => void = () => {
  };
  @Local prompt: string = '';
  private placeholderProposition: string =
    Res.s(AI_PROMPT_EXAMPLES[Math.floor(Math.random() * AI_PROMPT_EXAMPLES.length)]);
  private controller: TextAreaController = new TextAreaController();

  aboutToAppear(): void {
    const m = this.model;
    if (m) {
      if (m.keepConversationWhenPropositionIsDismissed) {
        const first = m.conversation.find((x) => x.type === 'user');
        if (first) {
          this.prompt = first.content;
        }
      }
      m.resetConversation();
    }
  }

  placeholder(): string {
    return this.model?.isReplying ? Res.s('aiPromptAnswer') : Res.s('aiPromptPlaceholder', this.placeholderProposition);
  }

  build() {
    Column({ space: Pad.medium }) {
      Row({ space: Pad.medium }) {
        AIHeaderView()
          .layoutWeight(1)
        Image($r('app.media.close'))
          .width(32)
          .height(32)
          .padding(8)
          .attributeModifier(iconTint($r('app.media.close'), $r('app.color.textSecondaryColor')))
          .accessibilityText(Res.s('buttonClose'))
          .onClick(() => this.onDismiss())
      }
      .width('100%')
      TextArea({ text: this.prompt, placeholder: this.placeholder(), controller: this.controller })
        .layoutWeight(1)
        .fontSize(16)
        .placeholderFont({ size: 16 })
        .placeholderColor($r('app.color.textTertiaryColor'))
        .backgroundColor(Color.Transparent)
        .caretColor($r('app.color.aiColor'))
        .border({ width: 1, color: $r('app.color.textFieldBorder'), radius: 4 })
        .padding(Pad.mini)
        .defaultFocus(true)
        .onChange((v: string) => this.prompt = v)
      Row() {
        Blank()
        Button(Res.s('aiPromptValidateButton'))
          .height(40)
          .padding({ left: Pad.medium, right: Pad.medium })
          .borderRadius(12)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(Color.White)
          // ikBorderedProminent disabled: grey fill, like iOS.
          .backgroundColor(this.prompt.length === 0 ? $r('app.color.textTertiaryColor') : $r('app.color.aiColor'))
          .enabled(this.prompt.length > 0)
          .onClick(() => {
            this.model?.addInitialPrompt(this.prompt);
            this.onDismiss();
          })
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding({ left: Pad.medium, right: Pad.medium, top: Pad.medium, bottom: Pad.medium + this.bottomInset })
    .backgroundColor($r('app.color.backgroundSecondaryColor'))
  }
}

/** AIPropositionView: the Euria proposition sheet with Refine, Insert and Retry. */
@ComponentV2
export struct AIPropositionView {
  @Param request: AIPropositionRequest | undefined = undefined;
  @Local errorShown: boolean = false;
  private willShowAIPrompt: boolean = false;
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.request?.model.createConversation();
  }

  aboutToDisappear(): void {
    if (this.willShowAIPrompt && this.request) {
      this.request.model.isShowingPrompt = true;
    }
    if (this.request) {
      this.request.model.isShowingProposition = false;
    }
  }

  @Monitor('request.model.error')
  onError(): void {
    this.errorShown = (this.request?.model.error ?? '') !== '';
    if (this.errorShown) {
      this.scroller.scrollEdge(Edge.Top);
    }
  }

  @Monitor('request.model.isShowingProposition')
  onShowing(): void {
    if (this.request && !this.request.model.isShowingProposition) {
      mainState.stack.pop();
    }
  }

  private dismiss(): void {
    mainState.stack.pop();
  }

  /** AIModel.didTapInsert */
  private async didTapInsert(): Promise<void> {
    const r = this.request;
    if (!r) {
      return;
    }
    const shouldReplaceBody = await r.handler.bodyHasUserEdition();
    if (shouldReplaceBody) {
      Dialogs.modal(Res.s('aiReplacementDialogTitle'), Res.s('aiReplacementDialogDescription'),
        Res.s('aiReplacementDialogPositiveButton'), () => this.splitPropositionAndInsert());
      return;
    }
    this.splitPropositionAndInsert();
  }

  private splitPropositionAndInsert(): void {
    const r = this.request;
    if (!r) {
      return;
    }
    const parts = r.model.splitSubjectAndBody();
    const subject = parts[0];
    const body = parts[1];
    if (subject.length > 0 && r.model.draft.subject.trim().length > 0) {
      Dialogs.modal(Res.s('aiReplaceSubjectTitle'), Res.s('aiReplaceSubjectDescription', subject),
        Res.s('aiReplacementDialogPositiveButton'), () => this.insert(subject, body), Res.s('buttonNo'),
        () => this.insert(undefined, body));
    } else {
      this.insert(subject.length > 0 ? subject : undefined, body);
    }
  }

  private insert(subject: string | undefined, body: string): void {
    this.request?.handler.replaceContent(subject, body);
    this.dismiss();
  }

  @Builder
  refineMenu() {
    Menu() {
      ForEach(AI_SHORTCUT_GROUPS, (group: AIShortcut[]) => {
        MenuItemGroup() {
          ForEach(group, (a: AIShortcut) => {
            MenuItem({ startIcon: a.icon, content: Res.s(a.label) })
              .enabled(!((this.request?.model.error ?? '') !== '' && a.id !== AI_REGENERATE.id))
              .onClick(() => {
                this.request?.model.executeShortcut(a);
              })
          }, (a: AIShortcut) => `${a.id}`)
        }
      }, (g: AIShortcut[]) => `${g[0].id}`)
    }
  }

  @Builder
  errorBlock() {
    // InformationBlockView with a dismiss button
    Row({ space: Pad.small }) {
      Image($r('app.media.warning_fill'))
        .width(16)
        .height(16)
        .attributeModifier(iconTint($r('app.media.warning_fill'), $r('app.color.orangeColor')))
      Text(aiErrorText(this.request?.model.error ?? ''))
        .attributeModifier(TS.body)
        .layoutWeight(1)
      Image($r('app.media.close'))
        .width(32)
        .height(32)
        .padding(10)
        .attributeModifier(iconTint($r('app.media.close'), $r('app.color.textSecondaryColor')))
        .accessibilityText(Res.s('buttonClose'))
        .onClick(() => {
          animateTo({ duration: 250 }, () => this.errorShown = false);
        })
    }
    .alignItems(VerticalAlign.Top)
    .width('100%')
    .padding(Pad.medium)
    .backgroundColor($r('app.color.textFieldColor'))
    .borderRadius(8)
    .margin({ bottom: Pad.medium })
  }

  @Builder
  bottomBar() {
    Row() {
      if (this.request &&
        (this.request.model.currentStyle() === 'standard' || this.request.model.currentStyle() === 'error')) {
        Row({ space: Pad.mini }) {
          Image($r('app.media.pencil'))
            .width(24)
            .height(24)
            .attributeModifier(iconTint($r('app.media.pencil'), $r('app.color.textSecondaryColor')))
          Text(Res.s('aiButtonRefine'))
            .fontSize(16)
            .fontColor($r('app.color.textSecondaryColor'))
        }
        .opacity(this.request.model.error !== '' ? 0.4 : 1)
        .enabled(this.request.model.error === '')
        .bindMenu(this.refineMenu())
      }
      Blank()
      if (this.request &&
        (this.request.model.currentStyle() === 'standard' || this.request.model.currentStyle() === 'error')) {
        Button() {
          Row({ space: Pad.mini }) {
            Image($r('app.media.check'))
              .width(16)
              .height(16)
              .attributeModifier(iconTint($r('app.media.check'), Color.White))
            Text(Res.s('aiButtonInsert'))
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .fontColor(Color.White)
          }
        }
        .height(40)
        .padding({ left: Pad.medium, right: Pad.medium })
        .borderRadius(12)
        .backgroundColor($r('app.color.aiColor'))
        .onClick(() => this.didTapInsert())
      } else if (this.request && this.request.model.currentStyle() === 'loadingError') {
        Button(Res.s('aiButtonRetry'))
          .height(40)
          .padding({ left: Pad.medium, right: Pad.medium })
          .borderRadius(12)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(Color.White)
          .backgroundColor($r('app.color.aiColor'))
          .onClick(() => {
            if (this.request) {
              this.request.model.keepConversationWhenPropositionIsDismissed = true;
            }
            this.willShowAIPrompt = true;
            this.dismiss();
          })
      }
    }
    .width('100%')
    .height(56)
    .padding({ left: Pad.medium, right: Pad.medium })
    .margin({ bottom: appState.bottomInset })
  }

  @Builder
  content() {
    Column() {
      Row() {
        TopBarButton({
          icon: $r('app.media.close'),
          dim: 18,
          label: Res.s('buttonClose'),
          action: () => this.dismiss()
        })
        Text(Res.s('aiPromptTitle'))
          .attributeModifier(TS.bodyMedium)
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
        Column()
          .width(44)
          .height(44)
      }
      .width('100%')
      .padding({ left: Pad.medium, right: Pad.medium, top: Pad.medium, bottom: Pad.mini })
      Stack({ alignContent: Alignment.Bottom }) {
        Scroll(this.scroller) {
          Column() {
            if (this.errorShown) {
              this.errorBlock()
            }
            Text(this.request?.model.lastMessage ?? '')
              .fontSize(16)
              .fontColor(this.request && (this.request.model.currentStyle() === 'loading' ||
                this.request.model.currentStyle() === 'loadingError') ?
                $r('app.color.textTertiaryColor') : $r('app.color.textPrimaryColor'))
              .copyOption(CopyOptions.LocalDevice)
              .enableDataDetector(true)
              .width('100%')
          }
          .padding({ left: Pad.medium, right: Pad.medium, bottom: Pad.medium })
        }
        .width('100%')
        .height('100%')
        .align(Alignment.Top)
        .backgroundColor($r('app.color.backgroundColor'))
        if (this.request && this.request.model.currentStyle() === 'loading') {
          // AIProgressView
          Column({ space: Pad.small }) {
            LoadingProgress()
              .width(40)
              .height(40)
              .color($r('app.color.textTertiaryColor'))
            Text(Res.s('aiPromptGenerationLoader'))
              .attributeModifier(TS.bodyMediumTertiary)
          }
          .width('100%')
          .padding({ top: 64, bottom: Pad.huge })
          .linearGradient({
            direction: GradientDirection.Top,
            colors: [[$r('app.color.backgroundColor'), 0], ['#BFFFFFFF', 0.66], [Color.Transparent, 1]]
          })
          .hitTestBehavior(HitTestMode.None)
        }
      }
      .layoutWeight(1)
      this.bottomBar()
    }
    .width('100%')
    .height('100%')
  }

  build() {
    NavDestination() {
      SheetCard({
        content: () => {
          this.content()
        }
      })
    }
    .mode(NavDestinationMode.DIALOG)
    .hideTitleBar(true)
  }
}
