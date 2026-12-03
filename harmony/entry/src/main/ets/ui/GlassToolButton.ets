@Component
export struct GlassToolButton {
  @Prop active: boolean = false;
  @Prop quiet: boolean = false;
  @Prop label: string = '';
  icon: Resource = $r('app.media.ic_settings_normal');
  activeIcon: Resource = $r('app.media.ic_settings_active');
  onPress: () => void = () => {};

  build() {
    Button({ type: ButtonType.Normal }) {
      Stack() {
        if (this.quiet) {
          Stack() {
            Image(this.icon).width(22).height(22)
            Image(this.activeIcon).width(20).height(20)
          }
          .opacity(0.55)
        } else {
          Image(this.active ? this.activeIcon : this.icon).width(20).height(20)
        }
      }
      .width(36)
      .height(36)
      .backgroundBlurStyle(this.quiet || this.active ? BlurStyle.NONE : BlurStyle.Thin,
        { colorMode: ThemeColorMode.LIGHT })
      .backgroundColor(this.quiet ? '#00000000' : (this.active ? '#E6141A24' : '#BFFFFFFF'))
      .linearGradient({ angle: 145, colors: this.quiet ? [['#00FFFFFF', 0], ['#00FFFFFF', 1]] :
        (this.active ? [['#E6242E3D', 0], ['#E6141A24', 1]] : [['#D9FFFFFF', 0], ['#73E7E7E7', 1]]) })
      .border({ width: 1, color: this.quiet ? '#00FFFFFF' : '#BFFFFFFF' })
      .borderRadius(11)
      .shadow({ radius: this.quiet ? 0 : 8, color: this.quiet ? '#00000000' : '#30000000', offsetY: 3 })
    }
    .width(44)
    .height(48)
    .backgroundColor(Color.Transparent)
    .borderRadius(12)
    .accessibilityText(this.label)
    .onClick(() => {
      this.onPress();
    })
  }
}
