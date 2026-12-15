import { ComponentContent } from '@kit.ArkUI';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad, TS } from '../../common/Styles';
import { appState } from '../../state/AppState';

/** Parameters of a text-field alert (mailCustomAlert with a TextField in iOS). */
export class InputDialogParams {
  title: string = '';
  description: string = '';
  placeholder: string = '';
  value: string = '';
  button: string = '';
  secure: boolean = false;
  validate: (s: string) => string = () => '';
  onDone: (s: string) => Promise<void> = async () => {
  };
  close: () => void = () => {
  };
}

@ComponentV2
struct InputDialog {
  @Param p: InputDialogParams = new InputDialogParams();
  @Local text: string = '';
  @Local error: string = '';
  @Local busy: boolean = false;

  aboutToAppear(): void {
    this.text = this.p.value;
  }

  build() {
    Column() {
      Text(this.p.title)
        .attributeModifier(TS.bodyMedium)
        .margin({ bottom: Pad.medium })
        .width('100%')
      if (this.p.description.length > 0) {
        Text(this.p.description)
          .attributeModifier(TS.bodySecondary)
          .margin({ bottom: Pad.medium })
          .width('100%')
      }
      TextInput({ text: this.text, placeholder: this.p.placeholder })
        .type(this.p.secure ? InputType.Password : InputType.Normal)
        .defaultFocus(true)
        .borderRadius(4)
        .borderWidth(1)
        .borderColor(this.error.length > 0 ? $r('app.color.redColor') : $r('app.color.textFieldBorder'))
        .backgroundColor(Color.Transparent)
        .onChange((v: string) => {
          this.text = v;
          this.error = v.trim().length > 0 ? this.p.validate(v.trim()) : '';
        })
      Text(this.error)
        .attributeModifier(TS.labelError)
        .margin({ top: Pad.micro, bottom: Pad.mini })
        .opacity(this.error.length > 0 ? 1 : 0)
        .width('100%')
      Row({ space: Pad.large }) {
        Text(Res.s('buttonCancel'))
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(settings.primary())
          .onClick(() => this.p.close())
        if (this.busy) {
          LoadingProgress()
            .width(24)
            .height(24)
            .color(settings.primary())
        } else {
          Text(this.p.button)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.text.trim().length > 0 && this.error.length === 0 ? settings.primary() :
              $r('app.color.textTertiaryColor'))
            .enabled(this.text.trim().length > 0 && this.error.length === 0)
            .onClick(async () => {
              this.busy = true;
              try {
                await this.p.onDone(this.text.trim());
                this.p.close();
              } catch (e) {
                this.busy = false;
              }
            })
        }
      }
      .width('100%')
      .justifyContent(FlexAlign.End)
      .margin({ top: Pad.mini })
    }
    .padding(Pad.large)
    .width('90%')
    .constraintSize({ maxWidth: 440 })
    .borderRadius(16)
    .backgroundColor($r('app.color.backgroundSecondaryColor'))
  }
}

@Builder
  function inputDialogBuilder(p: InputDialogParams) {
  InputDialog({ p: p })
}

/** AskForReviewView in a mailCustomAlert: title, then "No" and "Yes" (ModalButtonsView). */
class ReviewDialogParams {
  onLike: () => void = () => {
  };
  onDislike: () => void = () => {
  };
}

@Builder
  function reviewDialogBuilder(p: ReviewDialogParams) {
  Column() {
    Text(Res.s('reviewAlertTitle'))
      .attributeModifier(TS.bodyMedium)
      .width('100%')
      .margin({ bottom: Pad.large })
    Row({ space: Pad.large }) {
      Text(Res.s('buttonNo'))
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(settings.primary())
        .onClick(() => p.onDislike())
      Button(Res.s('buttonYes'))
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(settings.onAccent())
        .backgroundColor(settings.primary())
        .height(40)
        .padding({ left: Pad.large, right: Pad.large })
        .onClick(() => p.onLike())
    }
    .width('100%')
    .justifyContent(FlexAlign.End)
    .alignItems(VerticalAlign.Center)
  }
  .padding(Pad.large)
  .width('90%')
  .constraintSize({ maxWidth: 440 })
  .borderRadius(16)
  .backgroundColor($r('app.color.backgroundSecondaryColor'))
}

/** A mailCustomAlert with a title, a description and ModalButtonsView (secondary text button, primary filled). */
class ModalAlertParams {
  title: string = '';
  message: string = '';
  primary: string = '';
  secondary: string = '';
  onPrimary: () => void = () => {
  };
  onSecondary: () => void = () => {
  };
}

@Builder
  function modalAlertBuilder(p: ModalAlertParams) {
  Column() {
    if (p.title.length > 0) {
      Text(p.title)
        .attributeModifier(TS.bodyMedium)
        .width('100%')
        .margin({ bottom: Pad.large })
    }
    if (p.message.length > 0) {
      Text(p.message)
        .attributeModifier(TS.bodySecondary)
        .width('100%')
        .margin({ bottom: Pad.large })
    }
    Row({ space: Pad.large }) {
      if (p.secondary.length > 0) {
        Text(p.secondary)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(settings.primary())
          .onClick(() => p.onSecondary())
      }
      Button(p.primary)
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(settings.onAccent())
        .backgroundColor(settings.primary())
        .height(40)
        .padding({ left: Pad.large, right: Pad.large })
        .onClick(() => p.onPrimary())
    }
    .width('100%')
    .justifyContent(FlexAlign.End)
    .alignItems(VerticalAlign.Center)
  }
  .padding(Pad.large)
  .width('90%')
  .constraintSize({ maxWidth: 440 })
  .borderRadius(16)
  .backgroundColor($r('app.color.backgroundSecondaryColor'))
}

export class Dialogs {
  /** mailCustomAlert + ModalButtonsView; the secondary button (default "Cancel") only closes unless given an action. */
  static modal(title: string, message: string, primary: string, onPrimary: () => void, secondary?: string,
    onSecondary?: () => void): void {
    const ui = appState.ui;
    if (!ui) {
      return;
    }
    const p = new ModalAlertParams();
    p.title = title;
    p.message = message;
    p.primary = primary;
    p.secondary = secondary ?? Res.s('buttonCancel');
    const content = new ComponentContent(ui, wrapBuilder(modalAlertBuilder), p);
    const close = () => ui.getPromptAction().closeCustomDialog(content);
    p.onPrimary = () => {
      close();
      onPrimary();
    };
    p.onSecondary = () => {
      close();
      onSecondary?.();
    };
    ui.getPromptAction().openCustomDialog(content, { alignment: DialogAlignment.Center, autoCancel: true });
  }

  static review(onLike: () => void, onDislike: () => void): void {
    const ui = appState.ui;
    if (!ui) {
      return;
    }
    const p = new ReviewDialogParams();
    const content = new ComponentContent(ui, wrapBuilder(reviewDialogBuilder), p);
    const close = () => ui.getPromptAction().closeCustomDialog(content);
    p.onLike = () => {
      close();
      onLike();
    };
    p.onDislike = () => {
      close();
      onDislike();
    };
    ui.getPromptAction().openCustomDialog(content, { alignment: DialogAlignment.Center, autoCancel: true });
  }

  static input(p: InputDialogParams): void {
    const ui = appState.ui;
    if (!ui) {
      return;
    }
    const content = new ComponentContent(ui, wrapBuilder(inputDialogBuilder), p);
    p.close = () => {
      ui.getPromptAction().closeCustomDialog(content);
    };
    ui.getPromptAction().openCustomDialog(content, { alignment: DialogAlignment.Center, autoCancel: true });
  }

  /** DestructiveActionAlertView and the other confirmation alerts: mailCustomAlert + ModalButtonsView. */
  static confirm(
    title: string,
    message: string,
    button: string,
    action: () => void,
    destructive: boolean = true
  ): void {
    Dialogs.modal(title, message, button, action);
  }

  /** mailCustomAlert with a message only (e.g. the attachments global error). */
  static message(message: string, button: string): void {
    Dialogs.modal('', message, button, () => {
    }, '');
  }

  static alertButton(title: string, message: string, button: string): void {
    Dialogs.modal(title, message, button, () => {
    }, '');
  }

  static alert(title: string, message: string): void {
    Dialogs.modal(title, message, Res.s('buttonClose'), () => {
    }, '');
  }
}

/** AddLinkView of the iOS app: text + URL fields. */
export class LinkDialogParams {
  text: string = '';
  url: string = '';
  onDone: (url: string, text: string) => void = () => {
  };
  close: () => void = () => {
  };
}

@ComponentV2
struct LinkDialog {
  @Param p: LinkDialogParams = new LinkDialogParams();
  @Local text: string = '';
  @Local url: string = '';

  aboutToAppear(): void {
    this.text = this.p.text;
    this.url = this.p.url;
  }

  build() {
    Column({ space: Pad.medium }) {
      Text(Res.s('urlEntryTitle'))
        .attributeModifier(TS.bodyMedium)
        .width('100%')
      TextInput({ text: this.text, placeholder: this.url.length > 0 ? this.url : Res.s('addLinkTextPlaceholder') })
        .defaultFocus(true)
        .borderRadius(4)
        .borderWidth(1)
        .borderColor($r('app.color.textFieldBorder'))
        .backgroundColor(Color.Transparent)
        .onChange((v: string) => this.text = v)
      TextInput({ text: this.url, placeholder: Res.s('urlPlaceholder') })
        .type(InputType.URL)
        .borderRadius(4)
        .borderWidth(1)
        .borderColor($r('app.color.textFieldBorder'))
        .backgroundColor(Color.Transparent)
        .onChange((v: string) => this.url = v)
      Row({ space: Pad.large }) {
        Text(Res.s('buttonCancel'))
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(settings.primary())
          .onClick(() => this.p.close())
        Text(Res.s('buttonValid'))
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.url.length > 0 ? settings.primary() : $r('app.color.textTertiaryColor'))
          .enabled(this.url.length > 0)
          .onClick(() => {
            let u = this.url.trim();
            if (!/^\w+:/.test(u)) {
              u = `https://${u}`;
            }
            if (/\s/.test(u)) {
              appState.showSnack(Res.s('snackbarInvalidUrl'));
              return;
            }
            this.p.close();
            this.p.onDone(u, this.text);
          })
      }
      .width('100%')
      .justifyContent(FlexAlign.End)
    }
    .padding(Pad.large)
    .width('90%')
    .constraintSize({ maxWidth: 440 })
    .borderRadius(16)
    .backgroundColor($r('app.color.backgroundSecondaryColor'))
  }
}

@Builder
  function linkDialogBuilder(p: LinkDialogParams) {
  LinkDialog({ p: p })
}

export function showLinkDialog(p: LinkDialogParams): void {
  const ui = appState.ui;
  if (!ui) {
    return;
  }
  const content = new ComponentContent(ui, wrapBuilder(linkDialogBuilder), p);
  p.close = () => {
    ui.getPromptAction().closeCustomDialog(content);
  };
  ui.getPromptAction().openCustomDialog(content, { alignment: DialogAlignment.Center, autoCancel: true });
}
