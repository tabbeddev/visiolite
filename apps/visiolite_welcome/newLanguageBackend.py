import json
import gettext
import xml.etree.ElementTree as ET
from subprocess import run
from pathlib import Path
from typing import Iterable, TypedDict

from PySide6.QtCore import QObject, QTranslator, Signal, Slot, Property
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine

from kwin_virt_supported import KWIN_VIRTUAL_KEYBOARD_SUPPORTED
from socketBackend import SocketBackend


class IsNoneException(Exception):
    pass


def list_all_locales() -> Iterable[str]:
    result = run(
        ("localectl", "list-locales"), capture_output=True, text=True, check=True
    )
    return result.stdout.splitlines()


def raiseIfNone[T](value: T | None) -> T:
    """Raises IsNoneException when the value is None, else returns it"""
    if value is None:
        raise IsNoneException("Variable is None")
    return value


class LanguageEntry(TypedDict):
    name: str
    global_name: str
    locale: str
    country_alpha_2: str
    alpha_3: str
    supported: bool
    territory: str


class KeyboardEntry(TypedDict):
    name: str
    global_name: str
    id: str
    is_recommended: bool


class TimezoneEntry(TypedDict):
    name: str
    is_recommended: bool


class LanguageBackend(QObject):
    languagesChanged = Signal()
    keyboardsChanged = Signal()
    timezonesChanged = Signal()

    def __init__(
        self,
        app: QGuiApplication,
        engine: QQmlApplicationEngine,
        root: Path,
        ignore_settings: bool,
        socket: SocketBackend,
    ):
        super().__init__(app)

        self.app = app
        self.engine = engine
        self.qml_translator: QTranslator | None = None
        self.root_path = root
        self.socket = socket
        self.ignore_settings = ignore_settings

        self.available_translations = self.list_supported_translations()

        self._languages: list[LanguageEntry] = []
        self._keyboard_layouts: list[KeyboardEntry] = []
        self._timezones: dict[str, list[TimezoneEntry]] = {}

        self.update_languages()
        self._select_translation("eng")

    def write_plasma_setting(self, file: str, group: str, key: str, val: str | None):
        if self.ignore_settings:
            print(f"[LANG] Simulating plasma write with {file=} {group=} {key=} {val=}")
            return
        if not val:
            return

        return run(
            (
                "kwriteconfig6",
                "--notify",
                "--file",
                file,
                "--group",
                group,
                "--key",
                key,
                val,
            ),
            check=True,
        )

    def list_supported_translations(self):
        return {
            lang.name.split(".")[0]
            for lang in (self.root_path / "translations").iterdir()
            if lang.name.endswith(".qm")
        }

    def update_languages(self):
        self._languages.clear()
        with open("/usr/share/iso-codes/json/iso_639-2.json") as f:
            language_json = json.load(f)["639-2"]
        with open("/usr/share/iso-codes/json/iso_3166-1.json") as f:
            country_json = json.load(f)["3166-1"]

        locales = list_all_locales()

        def find_country_entry(territory: str):
            for country in country_json:
                if country.get("alpha_2") == territory:
                    return country

        def find_language_entry(language: str):
            for lang in language_json:
                if lang.get("alpha_2") == language or lang.get("alpha_3") == language:
                    return lang

        for locale in locales:
            if "_" not in locale or "@" in locale or not locale.endswith("UTF-8"):
                continue

            language, territory = locale.split("_", 1)
            territory = territory.split(".", 1)[0]
            country = find_country_entry(territory)

            if country is None:
                continue

            country_name = country["name"]
            flag = country["flag"]
            territory = country["alpha_3"]

            language_entry = find_language_entry(language)

            if not language_entry:
                continue

            name = language_entry["name"]
            alpha_3 = language_entry["alpha_3"]

            lang = [locale.split("_")[0]]
            translate_language = gettext.translation(
                "iso_639-2", fallback=True, languages=lang
            ).gettext
            translate_country = gettext.translation(
                "iso_3166-1", fallback=True, languages=lang
            ).gettext

            self._languages.append(
                {
                    "alpha_3": alpha_3,
                    "country_alpha_2": country["alpha_2"],
                    "name": f"{flag} {translate_language(name)} ({translate_country(country_name)})",
                    "global_name": f"{name} ({country_name})",
                    "locale": locale,
                    "supported": alpha_3 in self.available_translations,
                    "territory": territory,
                }
            )

        self._languages.sort(key=lambda v: v["name"][2:])
        self.languagesChanged.emit()

    def update_keyboards(self, locale: str, language_alpha3: str):
        print(f"[LANG] Searching for keyboard layouts for {locale=} {language_alpha3=}")
        self._keyboard_layouts.clear()

        with open("/usr/share/iso-codes/json/iso_3166-1.json") as f:
            country_json = json.load(f)["3166-1"]

        keyboard_xml = ET.parse(
            "/usr/share/xkeyboard-config-2/rules/evdev.xml"
        ).getroot()

        translate_keyboard = gettext.translation(
            "xkeyboard-config", fallback=True, languages=[locale.split("_")[0]]
        ).gettext

        layout_list = raiseIfNone(keyboard_xml.find("layoutList"))
        layouts = layout_list.findall("layout")

        def extract_flag(conf: ET.Element) -> str | None:
            country_list = conf.find("countryList")
            if country_list is None:
                return

            country_alpha2 = country_list.findtext("iso3166Id")
            if country_alpha2 is None:
                return

            for country in country_json:
                if country.get("alpha_2") == country_alpha2:
                    return country["flag"] + " "

        for idx, layout in enumerate(layouts):
            try:
                conf = raiseIfNone(layout.find("configItem"))
                is_recommended = False

                # Extract the flag
                prefix = extract_flag(conf)
                if prefix is None:
                    continue

                # Check if the layout is recommended for the current language
                language_list = conf.find("languageList")
                if language_list:
                    for language in language_list.findall("iso639Id"):
                        text = language.text
                        if not text:
                            continue
                        if text.lower() == language_alpha3:
                            is_recommended = True
                            break

                # Handle basic variant
                id = raiseIfNone(conf.findtext("name"))
                name = raiseIfNone(conf.findtext("description"))

                self._keyboard_layouts.append(
                    {
                        "is_recommended": is_recommended,
                        "global_name": name,
                        "name": prefix + translate_keyboard(name),
                        "id": id,
                    }
                )

                # Handle variants
                variant_list = layout.find("variantList")
                if variant_list is None:
                    continue

                for variant in variant_list.findall("variant"):
                    variant_conf = raiseIfNone(variant.find("configItem"))
                    variant_id = raiseIfNone(variant_conf.findtext("name"))
                    variant_name = raiseIfNone(variant_conf.findtext("description"))

                    self._keyboard_layouts.append(
                        {
                            "is_recommended": is_recommended,
                            "global_name": variant_name,
                            "name": prefix + translate_keyboard(variant_name),
                            "id": id + "-" + variant_id,
                        }
                    )

            except IsNoneException:
                print(f"[LANG] IsNoneException: Layout {idx} was not handled correctly")
                continue
        self._keyboard_layouts.sort(key=lambda v: v["name"][2:])
        self.keyboardsChanged.emit()

    def update_timezones(self, country_alpha2: str):
        print(f"[LANG] Searching for timezones for {country_alpha2=}")
        timezones: dict[str, list[TimezoneEntry]] = {}

        with open("/usr/share/iso-codes/json/iso_3166-1.json") as f:
            country_json = json.load(f)["3166-1"]

        def extract_flag(country_alpha2: str) -> str:
            for country in country_json:
                if country.get("alpha_2") == country_alpha2:
                    return country["flag"] + " "
            return ""

        with open("/usr/share/zoneinfo/zone1970.tab") as f:
            for line in f.readlines():
                if line.startswith("#"):
                    continue
                country, _, id = line.strip().split("\t")[:3]
                continent, city = id.split("/", 1)
                country = country[:2]

                if continent not in timezones:
                    timezones[continent] = []

                prefix = extract_flag(country)

                timezones[continent].append(
                    {"is_recommended": country == country_alpha2, "name": prefix + city}
                )

        self._timezones.clear()
        # Sort by key and the list inside the value
        for key, val in sorted(timezones.items(), key=lambda item: item[0]):
            self._timezones[key] = sorted(val, key=lambda v: v["name"][2:])

        self.timezonesChanged.emit()

    @Property(list, notify=languagesChanged)
    def languages(self):
        return self._languages

    @Property(list, notify=keyboardsChanged)
    def keyboards(self):
        return self._keyboard_layouts

    @Property(dict, notify=timezonesChanged)
    def timezones(self):
        return self._timezones

    def _select_translation(self, alpha3: str):
        print(f"[LANG] Translating to {alpha3}")
        if self.qml_translator is not None:
            self.app.removeTranslator(self.qml_translator)
            self.qml_translator = None

        if alpha3 not in self.available_translations:
            print("[LANG] Falling back to eng")
            alpha3 = "eng"

        _translator = QTranslator(self)
        path = self.root_path / "translations" / (alpha3 + ".qm")

        if _translator.load(str(path)):
            self.app.installTranslator(_translator)
            self.qml_translator = _translator

        self.engine.retranslate()

    @Slot(str, str, str)
    def selectLanguage(self, locale: str, langauge_alpha3: str, country_alpha2: str):
        print(f"[LANG] QML selected language {locale=} {langauge_alpha3=}")
        self._select_translation(langauge_alpha3)
        self.update_keyboards(locale, langauge_alpha3)
        self.update_timezones(country_alpha2)

        self.socket.callSocket({"action": "set-language", "locale": locale})
        self.write_plasma_setting("plasma-localerc", "Formats", "LANG", locale)

        # Technically is the virtual keyboard now dependant on the language and not the keyboard layout
        # But as it is virtual it will not cause problems like on physical keyboards
        # ... And I can't be bothered to do this now
        layout = locale.split(".")[0]
        if layout not in KWIN_VIRTUAL_KEYBOARD_SUPPORTED:
            layout = "en_US"

        self.write_plasma_setting(
            "plasmakeyboardrc", "General", "enabledLocales", layout
        )

    @Slot(str)
    def selectKeyboard(self, id: str):
        print(f"[LANG] QML selected keyboard {id=}")

        self.socket.callSocket({"action": "set-keyboard", "layout": id})

        variant = None
        if "-" in id:
            root, variant = id.split("-", 1)
        else:
            root = id

        for k, v in {
            "Use": "true",
            "LayoutList": root,
            "VariantList": variant,
        }.items():
            self.write_plasma_setting("kxkbrc", "Layout", k, v)

    @Slot(str)
    def selectTimezone(self, id: str):
        print(f"[LANG] QML selected timezone {id=}")
        self.socket.callSocket({"action": "set-timezone", "timezone": id})
