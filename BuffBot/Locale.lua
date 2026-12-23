-- BuffBot/Locale.lua — our own labels in the ten client languages. Spell and item names come
-- from the game already translated; only buttons, headings and default group names live here.
local _, NS = ...

local KEYS = { "newPreset", "copy", "namePh", "ok", "useFor", "solo", "group", "raid", "pvp", "spec1", "spec2",
    "classBuffs", "myItems", "searchPh", "groupsHead", "newGroup", "cancel", "save", "copySfx", "conflict",
    "none", "removeHint", "dragHint", "rename", "scale", "settings", "presets", "language", "gameLanguage", "reload", "delete", "spec", "close", "removeGroup", "newRemove", "unsaved", "askSave", "back", "addHint", "forgetHint" }

-- Row values follow KEYS; `g` are the default group names by index (saved presets keep the index).
-- The last one, Professions, sits second from the top of a new preset, under Remove.
local LOCALES = {
    enUS = { { "New preset", "Copy", "Preset name", "OK", "Use for:", "Solo", "Group", "Raid", "PvP", "Spec 1", "Spec 2",
        "Class abilities", "Inventory", "Search: item name or ID", "Groups · top to bottom", "+ New group",
        "Cancel", "Save", "(copy)", "Conflicts with:", "Nothing found", "Right-click: remove", "Drag to move", "Rename", "Buff button scale", "Settings", "Presets", "Language", "Game language", "Reload UI", "Delete", "Spec", "Close", "Remove", "+ Remove group", "Unsaved changes", "Save changes?", "Back to editing", "Right-click: add to the first group", "Shift + right-click: forget the item" },
        g = { "Auras", "Blessings", "Weapon", "Flasks", "Elixirs I", "Elixirs II", "Potions", "Scrolls I", "Scrolls II", "Food", "Professions" } },
    deDE = { { "Neues Preset", "Kopieren", "Name des Presets", "OK", "Verwenden für:", "Solo", "Gruppe", "Schlachtzug", "PvP", "Spez. 1", "Spez. 2",
        "Klassenfähigkeiten", "Inventar", "Suche: Name oder ID", "Gruppen · von oben nach unten", "+ Neue Gruppe",
        "Abbrechen", "Speichern", "(Kopie)", "Konflikt mit:", "Nichts gefunden", "Rechtsklick: entfernen", "Ziehen zum Verschieben", "Umbenennen", "Größe der Buff-Taste", "Einstellungen", "Presets", "Sprache", "Sprache des Spiels", "UI neu laden", "Löschen", "Spez.", "Schließen", "Entfernen", "+ Gruppe Entfernen", "Ungespeicherte Änderungen", "Änderungen speichern?", "Zurück zur Bearbeitung", "Rechtsklick: zur ersten Gruppe hinzufügen", "Umschalt + Rechtsklick: Gegenstand vergessen" },
        g = { "Auren", "Segen", "Waffe", "Fläschchen", "Elixiere I", "Elixiere II", "Tränke", "Rollen I", "Rollen II", "Essen", "Berufe" } },
    frFR = { { "Nouveau préréglage", "Copier", "Nom du préréglage", "OK", "Utiliser pour :", "Solo", "Groupe", "Raid", "JcJ", "Spé 1", "Spé 2",
        "Capacités de classe", "Inventaire", "Recherche : nom ou ID", "Groupes · de haut en bas", "+ Nouveau groupe",
        "Annuler", "Enregistrer", "(copie)", "En conflit avec :", "Aucun résultat", "Clic droit : retirer", "Glisser pour déplacer", "Renommer", "Taille du bouton", "Paramètres", "Préréglages", "Langue", "Langue du jeu", "Recharger l'IU", "Supprimer", "Spé", "Fermer", "Retirer", "+ Groupe Retirer", "Modifications non enregistrées", "Enregistrer les modifications ?", "Retour à l'édition", "Clic droit : ajouter au premier groupe", "Maj + clic droit : oublier l'objet" },
        g = { "Auras", "Bénédictions", "Arme", "Flacons", "Élixirs I", "Élixirs II", "Potions", "Parchemins I", "Parchemins II", "Nourriture", "Métiers" } },
    esES = { { "Nuevo preajuste", "Copiar", "Nombre del preajuste", "OK", "Usar para:", "Solo", "Grupo", "Banda", "JcJ", "Espec. 1", "Espec. 2",
        "Habilidades de clase", "Inventario", "Buscar: nombre o ID", "Grupos · de arriba abajo", "+ Nuevo grupo",
        "Cancelar", "Guardar", "(copia)", "En conflicto con:", "Sin resultados", "Clic derecho: quitar", "Arrastra para mover", "Renombrar", "Tamaño del botón", "Ajustes", "Preajustes", "Idioma", "Idioma del juego", "Recargar IU", "Borrar", "Espec.", "Cerrar", "Quitar", "+ Grupo Quitar", "Cambios sin guardar", "¿Guardar los cambios?", "Volver a editar", "Clic derecho: añadir al primer grupo", "Mayús + clic derecho: olvidar el objeto" },
        g = { "Auras", "Bendiciones", "Arma", "Frascos", "Elixires I", "Elixires II", "Pociones", "Pergaminos I", "Pergaminos II", "Comida", "Profesiones" } },
    ptBR = { { "Nova predefinição", "Copiar", "Nome da predefinição", "OK", "Usar para:", "Solo", "Grupo", "Raide", "JxJ", "Espec. 1", "Espec. 2",
        "Habilidades de classe", "Inventário", "Buscar: nome ou ID", "Grupos · de cima para baixo", "+ Novo grupo",
        "Cancelar", "Salvar", "(cópia)", "Conflita com:", "Nada encontrado", "Clique direito: remover", "Arraste para mover", "Renomear", "Tamanho do botão", "Configurações", "Predefinições", "Idioma", "Idioma do jogo", "Recarregar IU", "Excluir", "Espec.", "Fechar", "Remover", "+ Grupo Remover", "Alterações não salvas", "Salvar alterações?", "Voltar à edição", "Clique direito: adicionar ao primeiro grupo", "Shift + clique direito: esquecer o item" },
        g = { "Auras", "Bênçãos", "Arma", "Frascos", "Elixires I", "Elixires II", "Poções", "Pergaminhos I", "Pergaminhos II", "Comida", "Profissões" } },
    itIT = { { "Nuovo preset", "Copia", "Nome del preset", "OK", "Usa per:", "Solo", "Gruppo", "Incursione", "PvP", "Spec. 1", "Spec. 2",
        "Abilità di classe", "Inventario", "Cerca: nome o ID", "Gruppi · dall'alto in basso", "+ Nuovo gruppo",
        "Annulla", "Salva", "(copia)", "In conflitto con:", "Nessun risultato", "Clic destro: rimuovi", "Trascina per spostare", "Rinomina", "Dimensione del pulsante", "Impostazioni", "Preset", "Lingua", "Lingua del gioco", "Ricarica IU", "Elimina", "Spec.", "Chiudi", "Rimuovi", "+ Gruppo Rimuovi", "Modifiche non salvate", "Salvare le modifiche?", "Torna alla modifica", "Clic destro: aggiungi al primo gruppo", "Maiusc + clic destro: dimentica l'oggetto" },
        g = { "Aure", "Benedizioni", "Arma", "Tonici", "Elisir I", "Elisir II", "Pozioni", "Pergamene I", "Pergamene II", "Cibo", "Professioni" } },
    ruRU = { { "Новый пресет", "Копировать", "Название пресета", "OK", "Использовать для:", "Соло", "Группа", "Рейд", "PvP", "Спек 1", "Спек 2",
        "Способности класса", "Инвентарь", "Поиск: название или ID", "Группы · сверху вниз", "+ Новая группа",
        "Отмена", "Сохранить", "(копия)", "Конфликтует с:", "Ничего не нашлось", "Правый клик: убрать", "Тяни, чтобы передвинуть", "Переименовать", "Размер кнопки баффов", "Настройки", "Пресеты", "Язык", "Язык игры", "Перезагрузить UI", "Удалить", "Спек", "Закрыть", "Снять", "+ Группа «Снять»", "Есть несохранённые изменения", "Сохранить изменения?", "Вернуться к правке", "Правый клик: добавить в первую группу", "Shift + правый клик: забыть предмет" },
        g = { "Ауры", "Благословения", "Оружие", "Флаконы", "Эликсиры I", "Эликсиры II", "Зелья", "Свитки I", "Свитки II", "Еда", "Профессии" } },
    koKR = { { "새 프리셋", "복사", "프리셋 이름", "확인", "사용 조건:", "솔로", "파티", "공격대", "PvP", "전문화 1", "전문화 2",
        "직업 능력", "소지품", "검색: 이름 또는 ID", "그룹 · 위에서 아래로", "+ 새 그룹",
        "취소", "저장", "(사본)", "충돌하는 프리셋:", "결과 없음", "오른쪽 클릭: 제거", "끌어서 이동", "이름 변경", "버프 버튼 크기", "설정", "프리셋", "언어", "게임 언어", "UI 다시 불러오기", "삭제", "전문화", "닫기", "제거", "+ 제거 그룹", "저장되지 않은 변경 사항", "변경 사항을 저장할까요?", "편집으로 돌아가기", "오른쪽 클릭: 첫 그룹에 추가", "Shift + 오른쪽 클릭: 아이템 잊기" },
        g = { "오라", "축복", "무기", "영약", "비약 I", "비약 II", "물약", "두루마리 I", "두루마리 II", "음식", "전문 기술" } },
    zhCN = { { "新建方案", "复制", "方案名称", "确定", "用于：", "单人", "小队", "团队", "PvP", "专精1", "专精2",
        "职业技能", "背包", "搜索：名称或ID", "分组 · 从上到下", "+ 新建分组",
        "取消", "保存", "（副本）", "与以下方案冲突：", "未找到", "右键：移除", "拖动以移动", "重命名", "增益按钮大小", "设置", "方案", "语言", "游戏语言", "重载界面", "删除", "专精", "关闭", "移除", "+ 移除分组", "有未保存的更改", "保存更改？", "返回编辑", "右键：加入第一个分组", "Shift + 右键：忘记该物品" },
        g = { "光环", "祝福", "武器", "合剂", "药剂 I", "药剂 II", "药水", "卷轴 I", "卷轴 II", "食物", "专业" } },
    zhTW = { { "新增方案", "複製", "方案名稱", "確定", "用於：", "單人", "隊伍", "團隊", "PvP", "專精1", "專精2",
        "職業技能", "背包", "搜尋：名稱或ID", "分組 · 由上到下", "+ 新增分組",
        "取消", "儲存", "（副本）", "與以下方案衝突：", "找不到", "右鍵：移除", "拖曳以移動", "重新命名", "增益按鈕大小", "設定", "方案", "語言", "遊戲語言", "重新載入介面", "刪除", "專精", "關閉", "移除", "+ 移除分組", "有未儲存的變更", "儲存變更？", "返回編輯", "右鍵：加入第一個分組", "Shift + 右鍵：忘記該物品" },
        g = { "光環", "祝福", "武器", "精煉藥劑", "藥劑 I", "藥劑 II", "藥水", "卷軸 I", "卷軸 II", "食物", "專業" } },
}
LOCALES.esMX = LOCALES.esES
LOCALES.enGB = LOCALES.enUS

-- One shared table, refilled in place: files keep their `local T = NS.T` and see the change.
-- The client language at load; the language picked in Settings once saved variables are in (login).
local T = {}
function NS.SetLocale(code)
    local row = LOCALES[code] or LOCALES[GetLocale()] or LOCALES.enUS
    T.g = row.g
    for i, key in ipairs(KEYS) do T[key] = row[1][i] end
end
NS.SetLocale()
NS.T = T

-- Settings → Language: each language under its own name; nil follows the game.
NS.LANGUAGES = { { "enUS", "English" }, { "deDE", "Deutsch" }, { "frFR", "Français" }, { "esES", "Español" },
    { "ptBR", "Português" }, { "itIT", "Italiano" }, { "ruRU", "Русский" }, { "koKR", "한국어" },
    { "zhCN", "简体中文" }, { "zhTW", "繁體中文" } }
