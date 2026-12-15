import { fileIo as fs } from '@kit.CoreFileKit';
import { window } from '@kit.ArkUI';
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor as utd } from '@kit.ArkData';
import { fileUri } from '@kit.CoreFileKit';
import { UserProfile } from '../../api/Models';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { Pad } from '../../common/Styles';
import { iconTint } from '../../common/Tint';
import { appState } from '../../state/AppState';
import { TopBarButton } from '../main/ThreadListView';
import { BigButton } from '../onboarding/OnboardingView';

/** ContactCardLink of the ContactCard feature. */
export interface ContactCardLink {
  type: string; // linkedIn | x | instagram | facebook | website | other
  url: string;
}

/** ContactCard (saved as JSON like the iOS Codable struct). */
export interface ContactCard {
  id: number;
  firstName: string;
  lastName: string;
  email: string;
  phone: string;
  company?: string;
  avatarURL?: string;
  links?: ContactCardLink[];
}

/** ContactCardManager: <files>/ContactCards/<userId>.json */
export class ContactCardManager {
  static folder(): string {
    return `${appState.ctx!.filesDir}/ContactCards`;
  }

  static save(card: ContactCard, userId: number): void {
    const dir = ContactCardManager.folder();
    if (!fs.accessSync(dir)) {
      fs.mkdirSync(dir, true);
    }
    const f = fs.openSync(`${dir}/${userId}.json`, fs.OpenMode.CREATE | fs.OpenMode.TRUNC | fs.OpenMode.WRITE_ONLY);
    fs.writeSync(f.fd, JSON.stringify(card));
    fs.closeSync(f);
  }

  static cardFor(userId: number): ContactCard | undefined {
    const p = `${ContactCardManager.folder()}/${userId}.json`;
    try {
      if (!fs.accessSync(p)) {
        return undefined;
      }
      return JSON.parse(fs.readTextSync(p)) as ContactCard;
    } catch (e) {
      return undefined;
    }
  }

  static deleteCardFor(userId: number): void {
    try {
      fs.unlinkSync(`${ContactCardManager.folder()}/${userId}.json`);
    } catch (e) {
    }
  }

  /** ContactCard.makeVCardString */
  static vCard(c: ContactCard): string {
    let urls = '';
    (c.links ?? []).filter((l) => l.url.length > 0).forEach((l) => {
      urls += `URL:${l.url}\r\n`;
    });
    return `BEGIN:VCARD\r\nVERSION:3.0\r\nN:${c.lastName};${c.firstName};;;\r\nFN:${c.firstName} ${c.lastName}\r\n` +
      `ORG:${c.company ?? ''}\r\nTEL;TYPE=CELL:${c.phone}\r\nEMAIL;TYPE=INTERNET:${c.email}\r\n${urls}END:VCARD`;
  }
}

function linkIcon(type: string): Resource {
  switch (type) {
    case 'linkedIn':
      return $r('app.media.cc_linkedin');
    case 'instagram':
      return $r('app.media.cc_instagram');
    case 'facebook':
      return $r('app.media.cc_facebook');
    case 'x':
      return $r('app.media.cc_x');
    default:
      return $r('app.media.cc_link');
  }
}

class InfoRow {
  label: string;
  value: string;

  constructor(label: string, value: string) {
    this.label = label;
    this.value = value;
  }
}

/** ContactCardView of the Infomaniak features package: onboarding, form and QR code of the user's business card. */
@ComponentV2
export struct ContactCardView {
  @Param user: UserProfile | undefined = undefined;
  @Event onClose: () => void = () => {};
  @Local route: string = 'loading'; // loading | onBoarding | form | qrCode
  @Local card: ContactCard | undefined = undefined;
  @Local editing: boolean = false;
  // Form
  @Local firstName: string = '';
  @Local lastName: string = '';
  @Local email: string = '';
  @Local phone: string = '';
  @Local company: string = '';
  @Local linkedIn: string = '';
  @Local facebook: string = '';
  @Local instagram: string = '';
  @Local x: string = '';
  @Local website: string = '';
  @Local additionalURLs: string[] = [];
  @Local urlKeys: number[] = [];
  private nextKey: number = 0;
  private brightened: boolean = false;

  aboutToAppear(): void {
    const c = this.user ? ContactCardManager.cardFor(this.user.id) : undefined;
    this.card = c;
    this.go(c ? 'qrCode' : 'onBoarding');
  }

  aboutToDisappear(): void {
    this.setBright(false);
  }

  go(route: string): void {
    this.getUIContext().animateTo({ duration: 250 }, () => {
      this.route = route;
    });
    this.setBright(route === 'qrCode');
  }

  /** The QR code screen sets the screen brightness to full and restores it when it leaves. */
  setBright(on: boolean): void {
    if (on === this.brightened || !appState.ctx) {
      return;
    }
    this.brightened = on;
    window.getLastWindow(appState.ctx).then((w) => {
      w.setWindowBrightness(on ? 1.0 : -1).catch(() => {});
    }).catch(() => {});
  }

  openForm(existing: ContactCard | undefined): void {
    const u = this.user;
    this.editing = existing !== undefined;
    this.firstName = existing?.firstName ?? u?.first_name ?? '';
    this.lastName = existing?.lastName ?? u?.last_name ?? '';
    this.email = existing?.email ?? u?.email ?? '';
    this.phone = existing?.phone ?? (u?.phones && u.phones.length > 0 ? u.phones[0].phone : '');
    this.company = existing?.company ?? '';
    const links = existing?.links ?? [];
    const first = (t: string): string => links.find((l) => l.type === t)?.url ?? '';
    this.linkedIn = first('linkedIn');
    this.facebook = first('facebook');
    this.instagram = first('instagram');
    this.x = first('x');
    this.website = first('website');
    this.additionalURLs = links.filter((l) => l.type === 'other').map((l) => l.url);
    this.urlKeys = this.additionalURLs.map(() => this.nextKey++);
    this.go('form');
  }

  save(): void {
    if (this.firstName.length === 0 ||
      this.lastName.length === 0 ||
      this.email.length === 0 ||
      this.phone.length === 0) {
      appState.ui?.showAlertDialog({
        title: Res.s('cc_alertTitle'),
        message: Res.s('cc_alertDescription'),
        autoCancel: true,
        alignment: DialogAlignment.Center,
        confirm: { value: Res.s('cc_continueButton'), fontColor: settings.primary(), action: () => {} }
      });
      return;
    }
    const links: ContactCardLink[] = [];
    const add = (t: string, url: string) => {
      if (url.length > 0) {
        links.push({ type: t, url: url });
      }
    };
    add('website', this.website);
    add('linkedIn', this.linkedIn);
    add('facebook', this.facebook);
    add('instagram', this.instagram);
    add('x', this.x);
    this.additionalURLs.forEach((u: string) => {
      add('other', u);
    });
    const c: ContactCard = {
      id: this.card?.id ?? this.user?.id ?? 0,
      firstName: this.firstName,
      lastName: this.lastName,
      email: this.email,
      phone: this.phone,
      company: this.company,
      avatarURL: this.user?.avatar,
      links: links
    };
    try {
      ContactCardManager.save(c, this.user?.id ?? 0);
      this.card = c;
      this.go('qrCode');
    } catch (e) {
    }
  }

  cancelForm(): void {
    if (this.editing) {
      this.go('qrCode');
    } else {
      this.onClose();
    }
  }

  share(): void {
    const c = this.card;
    if (!c || !appState.ctx) {
      return;
    }
    const path = `${appState.ctx.cacheDir}/${c.firstName} ${c.lastName}.vcf`;
    const f = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.TRUNC | fs.OpenMode.WRITE_ONLY);
    fs.writeSync(f.fd, ContactCardManager.vCard(c));
    fs.closeSync(f);
    const data = new systemShare.SharedData({
      utd: utd.UniformDataType.VCARD, uri: fileUri.getUriFromPath(path),
      title: `${c.firstName} ${c.lastName}`
    });
    new systemShare.ShareController(data).show(appState.ctx, {
      previewMode: systemShare.SharePreviewMode.DETAIL,
      selectionMode: systemShare.SelectionMode.SINGLE
    }).catch(() => {});
  }

  confirmDelete(): void {
    appState.ui?.showAlertDialog({
      title: Res.s('cc_deleteAlertTitle'),
      message: Res.s('cc_deleteAlertDescription'),
      autoCancel: true,
      alignment: DialogAlignment.Center,
      buttons: [
        { value: Res.s('buttonCancel'), fontColor: settings.primary(), action: () => {} },
        {
          value: Res.s('cc_deleteButton'), fontColor: $r('app.color.redColor'), action: () => {
            ContactCardManager.deleteCardFor(this.user?.id ?? 0);
            this.onClose();
          }
        }
      ]
    });
  }

  @Builder
  header(leading: string, trailing: string) {
    Row() {
      if (leading === 'close') {
        TopBarButton({
          icon: $r('app.media.close'),
          dim: 18,
          label: Res.s('buttonClose'),
          action: () => this.onClose()
        })
      } else {
        Text(Res.s('buttonCancel'))
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.textPrimaryColor'))
          .onClick(() => this.cancelForm())
          .height(44)
          .padding({ left: Pad.medium, right: Pad.medium })
          .borderRadius(22)
          .backgroundColor($r('app.color.groupedCellColor'))
      }
      Text(Res.s('cc_contactCardTitle'))
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.textPrimaryColor'))
        .layoutWeight(1)
        .textAlign(TextAlign.Center)
        .maxLines(1)
      if (trailing === 'more') {
        Button({ type: ButtonType.Circle }) {
          Row({ space: 3 }) {
            ForEach([0, 1, 2], (i: number) => {
              Circle()
                .width(5)
                .height(5)
                .fill($r('app.color.textPrimaryColor'))
            }, (i: number) => `${i}`)
          }
        }
        .width(44)
        .height(44)
        .backgroundColor($r('app.color.backgroundColor'))
        .accessibilityText(Res.s('cc_buttonMore'))
        .bindMenu([
          { value: Res.s('cc_menuEdit'), icon: $r('app.media.pencil_plain'), action: () => this.openForm(this.card) },
          { value: Res.s('cc_deleteButton'), icon: $r('app.media.bin'), action: () => this.confirmDelete() }
        ])
      } else if (trailing === 'save') {
        Text(this.editing ? Res.s('buttonSave') : Res.s('cc_buttonCreate'))
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.textPrimaryColor'))
          .onClick(() => this.save())
          .height(44)
          .padding({ left: Pad.medium, right: Pad.medium })
          .borderRadius(22)
          .backgroundColor($r('app.color.groupedCellColor'))
      } else {
        Column()
          .width(44)
          .height(44)
      }
    }
    .width('100%')
    .height(64)
    .padding({ left: Pad.medium, right: Pad.medium })
  }

  @Builder
  onBoarding() {
    Stack({ alignContent: Alignment.Top }) {
      Image($r('app.media.cc_background_onboarding'))
        .width('100%')
        .height('50%')
        .objectFit(ImageFit.Fill)
        .attributeModifier(iconTint($r('app.media.cc_background_onboarding'), settings.navBar()))
      Column() {
        this.header('close', '')
        Scroll() {
          Column() {
            Column({ space: Pad.huge }) {
              Image(
                settings.accentColor === 'blue' ? $r('app.media.contact_card_blue') : $r('app.media.contact_card_pink')
              )
                .width('100%')
                .objectFit(ImageFit.Contain)
                .aspectRatio(1.1)
              Text(Res.s('cc_contactCardOnBoardingTitle'))
                .fontSize(22)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.textPrimaryColor'))
                .textAlign(TextAlign.Center)
            }
            .padding(Pad.medium)
            .constraintSize({ maxWidth: 300 })
            Text(Res.s('cc_contactCardOnBoardingDescription'))
              .fontSize(16)
              .fontColor($r('app.color.textSecondaryColor'))
              .textAlign(TextAlign.Center)
              .padding({ left: Pad.large, right: Pad.large, top: Pad.medium, bottom: Pad.medium })
            Column({ space: Pad.mini }) {
              ForEach([Res.s('cc_contactCardOnBoardingFirstItem'), Res.s('cc_contactCardOnBoardingSecondItem'),
              Res.s('cc_contactCardOnBoardingThirdItem')], (t: string) => {
                Row({ space: Pad.mini }) {
                  Image($r('app.media.cc_small_check'))
                    .width(16)
                    .height(16)
                    .objectFit(ImageFit.Contain)
                    .attributeModifier(iconTint($r('app.media.cc_small_check'), settings.primary()))
                  Text(t)
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.textPrimaryColor'))
                }
              }, (t: string) => t)
            }
            .alignItems(HorizontalAlign.Start)
            .padding({ left: Pad.large, right: Pad.large })
          }
          .width('100%')
          .padding({ top: 32, bottom: Pad.small })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.None)
        BigButton({ title: Res.s('cc_buttonCreate'), action: () => this.openForm(undefined) })
          .padding({ left: Pad.large, right: Pad.large, bottom: Pad.mini + appState.bottomInset })
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.backgroundColor'))
  }

  @Builder
  field(placeholder: string, value: string, type: InputType, onChange: (v: string) => void) {
    TextInput({ placeholder: placeholder, text: value })
      .type(type)
      .backgroundColor(Color.Transparent)
      .placeholderColor($r('app.color.textTertiaryColor'))
      .borderRadius(0)
      .padding({ left: 0, right: 0 })
      .height(48)
      .fontSize(17)
      .layoutWeight(1)
      .onChange((v: string) => onChange(v))
  }

  @Builder
  sectionTitle(title: string) {
    Text(title)
      .fontSize(14)
      .fontColor($r('app.color.textSecondaryColor'))
      .padding({ left: Pad.large + Pad.medium, bottom: Pad.mini, top: Pad.large })
      .width('100%')
  }

  @Builder
  generalFields() {
    Row() {
      this.field(`${Res.s('cc_firstName')}*`, this.firstName, InputType.Normal, (v) => this.firstName = v)
    }
    Divider()
      .color($r('app.color.elementsColor'))
    Row() {
      this.field(`${Res.s('cc_lastName')}*`, this.lastName, InputType.Normal, (v) => this.lastName = v)
    }
    Divider()
      .color($r('app.color.elementsColor'))
    Row() {
      this.field(`${Res.s('cc_email')}*`, this.email, InputType.Email, (v) => this.email = v)
    }
    Divider()
      .color($r('app.color.elementsColor'))
    Row() {
      this.field(`${Res.s('cc_phone')}*`, this.phone, InputType.PhoneNumber, (v) => this.phone = v)
    }
    Divider()
      .color($r('app.color.elementsColor'))
    Row() {
      this.field(Res.s('cc_company'), this.company, InputType.Normal, (v) => this.company = v)
    }
  }

  @Builder
  linkFields() {
    Row() {
      this.field(Res.s('cc_linkedIn'), this.linkedIn, InputType.URL, (v) => this.linkedIn = v)
    }
    Divider()
      .color($r('app.color.elementsColor'))
    Row() {
      this.field(Res.s('cc_facebook'), this.facebook, InputType.URL, (v) => this.facebook = v)
    }
    Divider()
      .color($r('app.color.elementsColor'))
    Row() {
      this.field(Res.s('cc_instagram'), this.instagram, InputType.URL, (v) => this.instagram = v)
    }
    Divider()
      .color($r('app.color.elementsColor'))
    Row() {
      this.field(Res.s('cc_x'), this.x, InputType.URL, (v) => this.x = v)
    }
    Divider()
      .color($r('app.color.elementsColor'))
    Row() {
      this.field(Res.s('cc_webSite'), this.website, InputType.URL, (v) => this.website = v)
    }
    ForEach(this.urlKeys, (k: number, i: number) => {
      Divider()
        .color($r('app.color.elementsColor'))
      Row() {
        this.field(Res.s('cc_otherUrl'), this.additionalURLs[i] ?? '', InputType.URL, (v) => {
          const idx = this.urlKeys.indexOf(k);
          if (idx >= 0) {
            this.additionalURLs[idx] = v;
          }
        })
        Image($r('app.media.cc_bin'))
          .width(20)
          .height(20)
          .objectFit(ImageFit.Contain)
          .attributeModifier(iconTint($r('app.media.cc_bin'), settings.primary()))
          .onClick(() => {
            const idx = this.urlKeys.indexOf(k);
            if (idx >= 0) {
              this.getUIContext().animateTo({ duration: 200 }, () => {
                this.additionalURLs.splice(idx, 1);
                this.urlKeys.splice(idx, 1);
              });
            }
          })
      }
    }, (k: number) => `${k}`)
    Divider()
      .color($r('app.color.elementsColor'))
    Row({ space: Pad.mini }) {
      Image($r('app.media.cc_add'))
        .width(20)
        .height(20)
        .objectFit(ImageFit.Contain)
        .attributeModifier(iconTint($r('app.media.cc_add'), settings.primary()))
      Text(Res.s('cc_addUrl'))
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(settings.primary())
    }
    .width('100%')
    .height(48)
    .onClick(() => {
      this.getUIContext().animateTo({ duration: 200 }, () => {
        this.additionalURLs.push('');
        this.urlKeys.push(this.nextKey++);
      });
    })
  }

  @Builder
  form() {
    Column() {
      Column() {
        this.header('cancel', 'save')
      }
      .backgroundColor(settings.navBar())
      Scroll() {
        Column() {
          this.sectionTitle(Res.s('cc_generalInformation'))
          Column() {
            this.generalFields()
          }
          .padding({ left: Pad.medium, right: Pad.medium })
          .margin({ left: Pad.medium, right: Pad.medium })
          .borderRadius(26)
          .backgroundColor($r('app.color.groupedCellColor'))
          this.sectionTitle(Res.s('cc_linksAndSocialNetwork'))
          Column() {
            this.linkFields()
          }
          .padding({ left: Pad.medium, right: Pad.medium })
          .margin({ left: Pad.medium, right: Pad.medium })
          .borderRadius(26)
          .backgroundColor($r('app.color.groupedCellColor'))
          Column()
            .height(Pad.large + appState.bottomInset)
        }
        .width('100%')
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.groupedBackgroundColor'))
  }

  infoRows(c: ContactCard): InfoRow[] {
    const rows: InfoRow[] = [];
    if (c.company && c.company.length > 0) {
      rows.push(new InfoRow(Res.s('cc_company'), c.company));
    }
    if (c.phone.length > 0) {
      rows.push(new InfoRow(Res.s('cc_phone'), c.phone));
    }
    const w = (c.links ?? []).find((l) => l.type === 'website');
    if (w) {
      rows.push(new InfoRow(Res.s('cc_webSite'), w.url));
    }
    return rows;
  }

  @Builder
  qrCode() {
    Column() {
      this.header('close', 'more')
      Scroll() {
        Column() {
          if (this.card) {
            // CardContentView
            Column() {
              Stack({ alignContent: Alignment.Top }) {
                Column()
                  .width('100%')
                  .height(80)
                  .backgroundColor(settings.primary())
                Column() {
                  QRCode(ContactCardManager.vCard(this.card))
                    .width(200)
                    .height(200)
                    .color(Color.Black)
                    .backgroundColor(Color.White)
                }
                .padding(Pad.large)
                .borderRadius(16)
                .backgroundColor($r('app.color.backgroundColor'))
                .shadow({ radius: 4, offsetY: 2, color: '#33000000' })
                .margin({ top: Pad.huge, bottom: Pad.small })
              }
              .width('100%')
              Column({ space: Pad.medium }) {
                Column({ space: Pad.micro }) {
                  Text(`${this.card.firstName} ${this.card.lastName}`)
                    .fontSize(22)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.textPrimaryColor'))
                    .textAlign(TextAlign.Center)
                  Text(this.card.email)
                    .fontSize(16)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(settings.primary())
                    .maxLines(1)
                    .minFontScale(0.7)
                    .maxFontScale(1)
                }
                .width('100%')
                .padding(Pad.medium)
                ForEach(this.infoRows(this.card), (r: InfoRow, i: number) => {
                  Row() {
                    Text(r.label)
                      .fontSize(15)
                      .fontColor($r('app.color.textSecondaryColor'))
                    Blank()
                    Text(r.value)
                      .fontSize(15)
                      .fontColor(settings.primary())
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .flexShrink(1)
                  }
                  .width('100%')
                  if (i < this.infoRows(this.card!).length - 1 ||
                    (this.card!.links ?? []).some((l) => l.type !== 'website')) {
                    Divider()
                      .color($r('app.color.elementsColor'))
                  }
                }, (r: InfoRow) => r.label)
                if ((this.card.links ?? []).some((l) => l.type !== 'website')) {
                  Row({ space: Pad.small }) {
                    ForEach((this.card.links ?? []).filter((l) => l.type !== 'website')
                      .slice(0, 4), (l: ContactCardLink) => {
                        Image(linkIcon(l.type))
                          .width(20)
                          .height(20)
                          .objectFit(ImageFit.Contain)
                          .attributeModifier(iconTint(linkIcon(l.type), settings.primary()))
                      }, (l: ContactCardLink, i: number) => `${i}`)
                    if ((this.card.links ?? []).filter((l) => l.type !== 'website').length > 4) {
                      Text(`+${(this.card.links ?? []).filter((l) => l.type !== 'website').length - 4}`)
                        .fontSize(15)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(settings.primary())
                    }
                    Blank()
                  }
                  .width('100%')
                }
              }
              .padding({ left: Pad.large, right: Pad.large, bottom: Pad.large })
              .width('100%')
            }
            .backgroundColor($r('app.color.backgroundColor'))
            .borderRadius(16)
            .clip(true)
            .margin(Pad.medium)
            .constraintSize({ maxWidth: 400 })
          }
        }
        .width('100%')
        .padding({ bottom: Pad.large })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
      BigButton({ title: Res.s('cc_sharedButton'), action: () => this.share() })
        .padding({ left: Pad.large, right: Pad.large, bottom: Pad.mini + appState.bottomInset })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(settings.navBar())
  }

  build() {
    Stack() {
      if (this.route === 'onBoarding') {
        this.onBoarding()
      } else if (this.route === 'form') {
        this.form()
      } else if (this.route === 'qrCode') {
        this.qrCode()
      } else {
        LoadingProgress()
          .width(32)
          .height(32)
      }
    }
    .width('100%')
    .height('100%')
  }
}
