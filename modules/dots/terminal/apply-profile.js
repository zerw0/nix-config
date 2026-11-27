ObjC.import("AppKit");

function run(argv) {
  const settings = JSON.parse(
    ObjC.unwrap($.NSString.stringWithContentsOfFileEncodingError(argv[0], $.NSUTF8StringEncoding, null)),
  );
  Object.keys(settings).forEach(key => {
    if (key !== "palette" && Array.isArray(settings[key])) settings[key] = settings[key][0];
  });
  const directory = argv[1];
  const preferences = $.NSUserDefaults.standardUserDefaults;
  const existing = preferences.persistentDomainForName("com.apple.Terminal");
  const domain = existing.js ? existing.mutableCopy : $.NSMutableDictionary.alloc.init;
  const existingProfiles = domain.objectForKey("Window Settings");
  const profiles = existingProfiles.js ? existingProfiles.mutableCopy : $.NSMutableDictionary.alloc.init;
  const name = "Ghostty";
  const existingProfile = profiles.objectForKey(name);
  const profile = existingProfile.js ? existingProfile.mutableCopy : $.NSMutableDictionary.alloc.init;

  const font = $.NSFontManager.sharedFontManager.fontWithFamilyTraitsWeightSize(
    settings["font-family"], 0, 5, settings["font-size"],
  );
  if (!ObjC.unwrap(font.fontName)) {
    throw new Error("Font is not installed: " + settings["font-family"]);
  }

  function set(key, value) {
    profile.setObjectForKey($(value), key);
  }

  function color(key, hex, alpha) {
    const channels = [1, 3, 5].map(offset => parseInt(hex.slice(offset, offset + 2), 16) / 255);
    const value = $.NSColor.colorWithSRGBRedGreenBlueAlpha(
      channels[0], channels[1], channels[2], alpha === undefined ? 1 : alpha,
    );
    profile.setObjectForKey($.NSKeyedArchiver.archivedDataWithRootObject(value), key);
  }

  set("name", name);
  set("type", "Window Settings");
  set("ProfileCurrentVersion", 2.09);
  set("FontAntialias", true);
  set("FontWidthSpacing", 1);
  set("FontHeightSpacing", 1 + parseFloat(settings["adjust-cell-height"]) / 100);
  set("BackgroundBlur", 0);
  set("UseBoldFonts", true);
  set("UseBrightBold", false);
  set("CursorType", 0);
  profile.setObjectForKey($.NSKeyedArchiver.archivedDataWithRootObject(font), "Font");
  color("BackgroundColor", settings.background, Number(settings["background-opacity"]));
  color("TextColor", settings.foreground);
  color("TextBoldColor", settings.foreground);
  color("CursorColor", settings["cursor-color"]);
  color("SelectionColor", settings["selection-background"]);

  const ansiKeys = [
    "ANSIBlackColor", "ANSIRedColor", "ANSIGreenColor", "ANSIYellowColor",
    "ANSIBlueColor", "ANSIMagentaColor", "ANSICyanColor", "ANSIWhiteColor",
    "ANSIBrightBlackColor", "ANSIBrightRedColor", "ANSIBrightGreenColor", "ANSIBrightYellowColor",
    "ANSIBrightBlueColor", "ANSIBrightMagentaColor", "ANSIBrightCyanColor", "ANSIBrightWhiteColor",
  ];
  settings.palette.forEach(entry => {
    const parts = entry.split("=");
    color(ansiKeys[Number(parts[0])], parts[1]);
  });

  const backup = directory + "/before-ghostty.plist";
  if (existing.js && !$.NSFileManager.defaultManager.fileExistsAtPath(backup)) {
    if (!existing.writeToFileAtomically(backup, true)) throw new Error("Could not back up Terminal preferences");
  }
  if (!profile.writeToFileAtomically(directory + "/Ghostty.terminal", true)) {
    throw new Error("Could not export Terminal profile");
  }

  profiles.setObjectForKey(profile, name);
  domain.setObjectForKey(profiles, "Window Settings");
  domain.setObjectForKey(name, "Default Window Settings");
  domain.setObjectForKey(name, "Startup Window Settings");
  preferences.setPersistentDomainForName(domain, "com.apple.Terminal");
  if (!preferences.synchronize) throw new Error("Could not save Terminal preferences");
  return "Terminal profile matched to Ghostty";
}
