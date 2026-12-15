/** MailTextStyle of the iOS app as attribute modifiers. */
export class TS implements AttributeModifier<TextAttribute> {
  size: number;
  weight: FontWeight;
  color: ResourceColor | undefined;

  constructor(size: number, weight: FontWeight, color?: ResourceColor) {
    this.size = size;
    this.weight = weight;
    this.color = color;
  }

  applyNormalAttribute(i: TextAttribute): void {
    i.fontSize(this.size).fontWeight(this.weight);
    if (this.color !== undefined) {
      i.fontColor(this.color);
    }
  }

  static header1: TS = new TS(22, FontWeight.Medium, $r('app.color.textPrimaryColor'));
  static header2: TS = new TS(18, FontWeight.Medium, $r('app.color.textPrimaryColor'));
  static header3: TS = new TS(16, FontWeight.Medium, $r('app.color.textPrimaryColor'));
  static body: TS = new TS(16, FontWeight.Regular, $r('app.color.textPrimaryColor'));
  static bodyMedium: TS = new TS(16, FontWeight.Medium, $r('app.color.textPrimaryColor'));
  static bodyMediumSecondary: TS = new TS(16, FontWeight.Medium, $r('app.color.textSecondaryColor'));
  static bodyMediumTertiary: TS = new TS(16, FontWeight.Medium, $r('app.color.textTertiaryColor'));
  static bodySecondary: TS = new TS(16, FontWeight.Regular, $r('app.color.textSecondaryColor'));
  static bodyError: TS = new TS(16, FontWeight.Regular, $r('app.color.redColor'));
  static bodySmall: TS = new TS(14, FontWeight.Regular, $r('app.color.textPrimaryColor'));
  static bodySmallMedium: TS = new TS(14, FontWeight.Medium, $r('app.color.textPrimaryColor'));
  static bodySmallSecondary: TS = new TS(14, FontWeight.Regular, $r('app.color.textSecondaryColor'));
  static bodySmallTertiary: TS = new TS(14, FontWeight.Regular, $r('app.color.textTertiaryColor'));
  static bodySmallWarning: TS = new TS(14, FontWeight.Regular, $r('app.color.orangeColor'));
  static label: TS = new TS(12, FontWeight.Regular, $r('app.color.textPrimaryColor'));
  static labelMedium: TS = new TS(12, FontWeight.Medium, $r('app.color.textPrimaryColor'));
  static labelSecondary: TS = new TS(12, FontWeight.Regular, $r('app.color.textSecondaryColor'));
  static labelError: TS = new TS(12, FontWeight.Regular, $r('app.color.redColor'));
}

/** IKPadding values. */
export class Pad {
  static micro: number = 4;
  static mini: number = 8;
  static small: number = 12;
  static medium: number = 16;
  static large: number = 24;
  static huge: number = 32;
  static giant: number = 48;
}
