import UIAbility from '@ohos.app.ability.UIAbility';
import { Configuration } from '@ohos.app.ability.Configuration';
import ConfigurationConstant from '@ohos.app.ability.ConfigurationConstant';
import window from '@ohos.window';
export default class EntryAbility extends UIAbility {
  private publishAppearance(config: Configuration): void {
    const mode = config.colorMode;
    if (mode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK ||
        mode === ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT) {
      AppStorage.setOrCreate<boolean>('JobsIM.hostDark', mode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
    }
  }

  onConfigurationUpdate(config: Configuration): void {
    this.publishAppearance(config);
  }

  onForeground(): void {
    this.publishAppearance(this.context.config);
    AppStorage.setOrCreate<boolean>('JobsIM.foreground', true);
  }
  onBackground(): void { AppStorage.setOrCreate<boolean>('JobsIM.foreground', false); }
  onWindowStageCreate(stage: window.WindowStage): void {
    this.publishAppearance(this.context.config);
    stage.loadContent('pages/Index');
  }
}
