/** Namen der Seiten, die über den Navigationsstapel geöffnet werden. */
export class Route {
  static readonly LANGUAGE: string = 'language';
  static readonly INPUT: string = 'input';
  static readonly APPEARANCE: string = 'appearance';
  static readonly DICTIONARY: string = 'dictionary';
  static readonly TOUCH_ADAPT: string = 'touch-adapt';
  static readonly DEVELOPER: string = 'developer';
  static readonly ABOUT: string = 'about';
}

/** Der eine Navigationsstapel der App; die Seiten öffnen und schließen sich darüber. */
export class SettingsNav {
  static readonly stack: NavPathStack = new NavPathStack();

  static open(route: string): void {
    SettingsNav.stack.pushPathByName(route, '');
  }

  static back(): void {
    SettingsNav.stack.pop();
  }
}
