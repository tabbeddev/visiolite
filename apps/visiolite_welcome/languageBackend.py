import langtable
from PySide6.QtCore import Property, QObject, QTranslator, Signal, Slot
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine
from pathlib import Path
from typing import Optional


def get_language_code_from_locale(locale: str):
    return locale.split("_")[0].split(".")[0]


class LanguageBackend(QObject):
    languagesChanged = Signal()
    languageSelected = Signal(str)

    def __init__(
        self, app: QGuiApplication, engine: QQmlApplicationEngine, root: Path
    ) -> None:
        super().__init__(app)

        self._app = app
        self._engine = engine
        self._translator: Optional[QTranslator] = None
        self._root_path = root

        self._languages: list[dict] = []

        self.available_translatios = self.list_supported_translations()

        for language in langtable.list_all_languages():
            name: str = langtable.language_name(language)
            locales: list[str] = langtable.list_common_locales(language)
            if not locales or not name.isalnum():
                continue

            code = get_language_code_from_locale(locales[0])
            supported = code in self.available_translatios

            self._languages.append(
                {
                    "name": name,
                    "locale": locales[0],
                    "app_supported": supported,
                }
            )

        self._languages.sort(key=lambda v: v["name"])
        self.selectLanguage("en")

    def list_supported_translations(self):
        return {
            lang.name.split(".")[0]
            for lang in (self._root_path / "translations").iterdir()
            if lang.name.endswith(".qm")
        }

    @Property(list, notify=languagesChanged)
    def languages(self) -> list[dict]:
        return self._languages

    def set_languages(self, items: list[dict]) -> None:
        self._languages = items
        self.languagesChanged.emit()

    @Slot(str)
    def selectLanguage(self, locale: str) -> None:
        print(f"Ausgewählte Locale aus QML: {locale=}")
        self.languageSelected.emit(locale)

        language_code = get_language_code_from_locale(locale)
        if language_code not in self.available_translatios:
            language_code = "en"

        if self._translator is not None:
            self._app.removeTranslator(self._translator)
            self._translator = None

        _translator = QTranslator(self)
        path = self._root_path / "translations" / (language_code + ".qm")
        if _translator.load(str(path)):
            self._app.installTranslator(_translator)
            self._translator = _translator

        self._engine.retranslate()
