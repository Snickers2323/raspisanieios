// Запусти в Scriptable ОДИН раз: копирует расписание в буфер обмена,
// потом в приложении «Расписание»: Настройки → Импорт из Scriptable.
const fm = FileManager.local();
const p = fm.joinPath(fm.documentsDirectory(), "raspisanie.json");
if (fm.fileExists(p)) {
  Pasteboard.copyString(fm.readString(p));
  const a = new Alert();
  a.title = "Скопировано ✅";
  a.message = "Теперь открой приложение «Расписание» → Настройки → Импорт из Scriptable.";
  a.addAction("Ок");
  await a.present();
} else {
  const a = new Alert();
  a.title = "Файл не найден";
  a.message = "Сначала запусти основной скрипт расписания хотя бы раз.";
  a.addAction("Ок");
  await a.present();
}
Script.complete();
