# Dot-sourced from the signed-install check in a disposable Windows session.
# The local fixture never dispatches a real message.
function Open-MailRow([string]$subject) {
  $buttons=[Windows.Automation.PropertyCondition]::new(
    [Windows.Automation.AutomationElement]::ControlTypeProperty,[Windows.Automation.ControlType]::Button)
  $text=[Windows.Automation.PropertyCondition]::new(
    [Windows.Automation.AutomationElement]::ControlTypeProperty,[Windows.Automation.ControlType]::Text)
  foreach ($button in $window.FindAll([Windows.Automation.TreeScope]::Descendants,$buttons)) {
    if ($button.Current.IsEnabled -and ($button.Current.Name -like "*$subject*" -or
        @($button.FindAll([Windows.Automation.TreeScope]::Descendants,$text) |
          Where-Object { $_.Current.Name -like "*$subject*" }).Count -gt 0)) {
      $button.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke()
      return
    }
  }
  throw "Could not open synthetic message '$subject' by its accessible row"
}

# Windows PowerShell 5 reads this checked-out UTF-8 BOM file correctly.
function Check-VaultCancel {
  Click $labels.projects
  Click 'Продолжить редактирование'
  $original=(Find-Item $labels.title 'Edit').GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).Current.Value
  if($original -ne 'Synthetic locker'){ throw 'Canceling navigation lost the vault edit' }
  if(Count-Event sealed){ throw 'Canceling navigation saved the vault edit' }
  Write-Host 'Canceled navigation returned to the original unsaved vault record.'
}

$newNavigation = [version]($env:SESSION_TAG.Substring(1)) -ge [version]'0.1.19'
$richChat = [version]($env:SESSION_TAG.Substring(1)) -ge [version]'0.1.20'
if ($newNavigation) {
  $null=New-Item -ItemType File comms-empty-mail
  try {
    Click 'Почта'
    $hint=Find-Item 'Подключите ящик, чтобы читать*' 'Text'
    $action=Find-Item 'Подключить ящик'
    $gap=$action.Current.BoundingRectangle.Top - $hint.Current.BoundingRectangle.Bottom
    if($gap -lt -1 -or $gap -gt 30) { throw "Detached empty mail action: $gap pixels" }
    Save-Views 'mail-empty'
    Click 'Подключить ящик'
    Click 'Через IMAP и SMTP'
    $null=Find-Item 'Название ящика' 'Edit'
    Click 'Отмена'
    $null=Find-Item 'Через IMAP и SMTP'
  } finally { Remove-Item comms-empty-mail -ErrorAction SilentlyContinue }
  Click 'Проекты'
  Fill 'Поиск по проектам' 'Orbit'
  Click 'Увеличить обложку · Orbit'
  $null=Find-Item 'По размеру окна'
  Save-Views 'project-cover'
  Click 'Увеличить'
  Click 'Увеличить'
  function Cover-Scroll {
    $condition=[Windows.Automation.PropertyCondition]::new([Windows.Automation.AutomationElement]::IsScrollPatternAvailableProperty,$true)
    foreach($element in $window.FindAll([Windows.Automation.TreeScope]::Descendants,$condition)){
      $pattern=$element.GetCurrentPattern([Windows.Automation.ScrollPattern]::Pattern)
      if(!$element.Current.IsOffscreen -and $pattern.Current.HorizontallyScrollable){ return $pattern }
    }
    throw 'Zoomed image has no horizontal scroll area'
  }
  $zoom=Cover-Scroll
  $zoom.SetScrollPercent(50,-1)
  Start-Sleep -Milliseconds 250
  $oldPercent=$zoom.Current.HorizontalScrollPercent
  $before=Count-Event 'workspace'
  Click 'Обновить данные'
  Require-Event workspace ($before+1)
  $null=Find-Item 'По размеру окна'
  $zoom=Cover-Scroll
  if($oldPercent -lt 1 -or [Math]::Abs($zoom.Current.HorizontalScrollPercent-$oldPercent) -gt 2){ throw 'Reload lost the zoomed image viewport' }
  Click '*К проектам'
  $query=Find-Item 'Поиск по проектам' 'Edit'
  if ($query.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).Current.Value -ne 'Orbit') { throw 'Cover reader discarded project search' }
  Fill 'Поиск по проектам' ''
  Click 'Заметки'
  if($richChat){ Save-Views 'notes' }
  Fill 'Найти' 'Window sample'
  Click 'Изменить'
  Fill 'Текст' 'Edited sample body'
  Click 'Сохранить'
  Require-Event 'note-edited'
  $query=Find-Item 'Найти' 'Edit'
  if ($query.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).Current.Value -ne 'Window sample') { throw 'Editing a note cleared the search' }
  $null=Find-Item 'Edited sample body' 'Text'
  if($richChat){
    function Check-LibraryEmpty([string]$title,[string]$action){
      $hint=Find-Item $title 'Text'
      $button=Find-Item $action
      $a=$hint.Current.BoundingRectangle
      $b=$button.Current.BoundingRectangle
      if($a.Width -lt 1 -or $b.Width -lt 1 -or [Math]::Abs(($a.X+$a.Width/2)-($b.X+$b.Width/2)) -gt 5 -or
          ($b.Top-$a.Bottom) -lt -1 -or ($b.Top-$a.Bottom) -gt 36){ throw "Detached empty state: $title / $action" }
    }
    function Invoke-Ancestor([string]$label,$patternId){
      $node=Find-Item $label 'Text'
      while($node -and $node.Current.ControlType -ne [Windows.Automation.ControlType]::Window){
        $control=$null
        if($node.TryGetCurrentPattern($patternId,[ref]$control)){
          if($patternId -eq [Windows.Automation.ExpandCollapsePattern]::Pattern){
            if($control.Current.ExpandCollapseState -ne [Windows.Automation.ExpandCollapseState]::Expanded){ $control.Expand() }
          }else{ $control.Invoke() }
          Start-Sleep -Milliseconds 300
          return
        }
        $node=[Windows.Automation.TreeWalker]::RawViewWalker.GetParent($node)
      }
      throw "Missing action for '$label'"
    }
    Click 'Команда'
    $null=Find-Item 'Активные задачи по участникам' 'Text'
    Invoke-Ancestor 'Sample*·*1' ([Windows.Automation.ExpandCollapsePattern]::Pattern)
    Invoke-Ancestor 'Peer*·*1' ([Windows.Automation.ExpandCollapsePattern]::Pattern)
    if((Find-Item 'Old assignment' 'Text' 1) -or (Find-Item 'Deferred assignment' 'Text' 1)){ throw 'Inactive task in team directory' }
    Invoke-Ancestor 'Paint the moon' ([Windows.Automation.InvokePattern]::Pattern)
    Click '*К команде'
    $null=Find-Item 'Paint the moon' 'Text'
    Click 'Инфраструктура'
    Fill 'Найти' 'orbit.example.invalid'
    $null=Find-Item 'Example host' 'Text'
    Fill 'Найти' ''
    Save-Views 'infrastructure'
    Click 'Привязать'
    $null=Find-Item 'Привязать проект «Other»' 'Text'
    Fill 'Роль' 'secondary-role'
    Fill 'Адрес' 'other.example.invalid'
    Click 'Привязать'
    Require-Event 'sample-bound'
    Fill 'Найти' 'secondary-role'
    $null=Find-Item 'Example host' 'Text'
    $null=Find-Item '*Other*secondary-role*other.example.invalid*' 'Text'
    Fill 'Найти' ''
    if(Find-Item 'Привязать' 'Button' 1){ throw 'Bound project still appears unassigned' }
    Click 'Документы'
    Check-LibraryEmpty 'Документов пока нет' 'Добавить документ'
    if(Find-Item 'Разблокировать изображения' 'Button' 1){ throw 'Empty library offers to unlock nonexistent images' }
    Save-Views 'documents-empty'
    $null=New-Item -ItemType File comms-empty-notes
    try{
      Click 'Заметки'
      Check-LibraryEmpty 'Заметок пока нет' 'Новая заметка'
      Save-Views 'notes-empty'
    }finally{ Remove-Item comms-empty-notes -ErrorAction SilentlyContinue }
  }
  $null=New-Item -ItemType File comms-long-board
  try {
    Click 'Трекер'
    $id=[Windows.Automation.PropertyCondition]::new([Windows.Automation.AutomationElement]::AutomationIdProperty,'Scroll')
    function Page-Scroll {
      $element=$window.FindFirst([Windows.Automation.TreeScope]::Descendants,$id)
      return $element.GetCurrentPattern([Windows.Automation.ScrollPattern]::Pattern)
    }
    # Navigation briefly disables the shell while fetching the newly-seeded
    # board. The root ScrollViewer is shared with the preceding empty Notes page.
    $null=Find-Item 'Задача *Sample item *'
    $didScroll=$false
    for($attempt=0;$attempt -lt 60 -and !$didScroll;$attempt++){
      $viewport=$window.FindFirst([Windows.Automation.TreeScope]::Descendants,$id)
      if($viewport -and $viewport.Current.IsEnabled){
        $board=$viewport.GetCurrentPattern([Windows.Automation.ScrollPattern]::Pattern)
        if($board.Current.VerticallyScrollable){
          try{
            $board.SetScrollPercent(-1,60)
            $didScroll=$true
          }catch [Windows.Automation.ElementNotEnabledException]{}
        }
      }
      if(!$didScroll){Start-Sleep -Milliseconds 200}
    }
    if(!$didScroll){throw 'Populated tracker did not provide an enabled vertical scrollbar'}
    Start-Sleep -Milliseconds 450
    $atRest=$board.Current.VerticalScrollPercent
    $pageView=$window.FindFirst([Windows.Automation.TreeScope]::Descendants,$id).Current.BoundingRectangle
    $buttons=[Windows.Automation.PropertyCondition]::new([Windows.Automation.AutomationElement]::ControlTypeProperty,[Windows.Automation.ControlType]::Button)
    $visible=$null
    foreach($candidate in $window.FindAll([Windows.Automation.TreeScope]::Descendants,$buttons)){
      if($candidate.Current.IsOffscreen -or $candidate.Current.Name -notlike 'Задача *Sample item *'){ continue }
      $rect=$candidate.Current.BoundingRectangle
      if($rect.Top -gt $pageView.Top+5 -and $rect.Bottom -lt $pageView.Bottom-5 -and $rect.Width -gt 20){
        $visible=$candidate
        break
      }
    }
    if(!$visible){ throw "No complete synthetic card at measured board position $atRest" }
    $name=$visible.Current.Name
    $null=(New-Object -ComObject WScript.Shell).AppActivate($proc.Id)
    $visible.SetFocus()
    Start-Sleep -Milliseconds 200
    $boardPercent=$board.Current.VerticalScrollPercent
    Write-Host "Board before entering visible $name at $atRest%, after focus $boardPercent%, viewport $($board.Current.VerticalViewSize)%"
    if($boardPercent -lt 5 -or [Math]::Abs($boardPercent-$atRest) -gt 2){ throw 'Selecting a visible card moved the board unexpectedly' }
    $visible.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke()
    Require-Event sample-task
    $null=Find-Item $labels.copy
    Click '*К задачам'
    $null=Find-Item $name
    $samples=@()
    for($i=0;$i -lt 6;$i++){
      $board=Page-Scroll
      $samples+=$board.Current.VerticalScrollPercent
      Start-Sleep -Milliseconds 150
    }
    Write-Host "Board after returning from $name at $($samples -join ', ')%, viewport $($board.Current.VerticalViewSize)%"
    if([Math]::Abs($samples[-1]-$boardPercent) -gt 2){ $boardFailure="Task return lost the board position ($boardPercent -> $($samples[-1]))" }
  } finally { Remove-Item comms-long-board -ErrorAction SilentlyContinue }

  Click ($labels.inbox+'*')
  Click 'Все'
  function Inbox-ListHeight {
    $textType=[Windows.Automation.PropertyCondition]::new([Windows.Automation.AutomationElement]::ControlTypeProperty,[Windows.Automation.ControlType]::Text)
    $walker=[Windows.Automation.TreeWalker]::RawViewWalker
    foreach($text in $window.FindAll([Windows.Automation.TreeScope]::Descendants,$textType)){
      if($text.Current.Name -notlike '*Paint the moon'){continue}
      $parent=$walker.GetParent($text)
      while($parent -and $parent.Current.ControlType -ne [Windows.Automation.ControlType]::Window){
        if($parent.Current.ClassName -eq 'ScrollViewer'){
          if($parent.Current.AutomationId -ne 'Scroll'){ return $parent.Current.BoundingRectangle.Height }
          break
        }
        $parent=$walker.GetParent($parent)
      }
    }
    throw 'Inbox list viewport missing'
  }
  $rect=$window.Current.BoundingRectangle
  try{
    [void][FocusProbe]::MoveWindow($proc.MainWindowHandle,0,0,1180,625,$true)
    Start-Sleep -Milliseconds 350
    $smallHeight=Inbox-ListHeight
    [void][FocusProbe]::MoveWindow($proc.MainWindowHandle,0,0,1180,880,$true)
    Start-Sleep -Milliseconds 350
    $largeHeight=Inbox-ListHeight
    if($largeHeight -le $smallHeight+12){ throw 'Inbox list did not follow the larger window' }
    Write-Host "Inbox list height followed window resize: $smallHeight -> $largeHeight"
  }finally{ [void][FocusProbe]::MoveWindow($proc.MainWindowHandle,[int]$rect.X,[int]$rect.Y,[int]$rect.Width,[int]$rect.Height,$true) }
}
Click 'Почта'
Click 'Все входящие'
Require-Event 'comms-combined'
$null=Find-Item '*Unavailable desk*' 'Text'
Click 'Ещё письма'
Require-Event 'comms-older'
$null=Find-Item '*Team review*' 'Text'
Save-Views 'mail-all'
Open-MailRow 'Team review'
Require-Event 'comms-read-review'
$null=Find-Item 'Body for Review desk' 'Text'
$null=Find-Item '*sample.txt*' 'Button'
Require-Event 'comms-inline-image'
$preview=Find-Item 'sample-layout.png' 'Image'
for($i=0;$i -lt 30 -and $preview.Current.BoundingRectangle.Height -lt 40;$i++) { Start-Sleep -Milliseconds 100 }
if ($preview.Current.BoundingRectangle.Width -lt 80 -or $preview.Current.BoundingRectangle.Height -lt 40) { throw 'Attached image did not become visible without a click' }
Save-Views 'mail-image'
if (Find-Item 'Ответить' 'Button' 1) { throw 'Read-only account offers a reply' }
Click '*Все входящие'
Require-Event 'comms-combined' 2
if($newNavigation) {
  $null=Find-Item '*Team review*' 'Text'
  Require-Event 'comms-older' 2
}
Open-MailRow 'Personal review'
Require-Event 'comms-read-studio'
$null=Find-Item 'Body for Studio desk*' 'Text'
if($richChat){
  $originalRect=$window.Current.BoundingRectangle
  $scale=[FocusProbe]::GetDpiForWindow($proc.MainWindowHandle)/96.0
  $heights=@()
  try{
    foreach($width in 850,1400){
      [void][FocusProbe]::MoveWindow($proc.MainWindowHandle,0,0,$width,760,$true)
      Start-Sleep -Milliseconds 450
      $body=(Find-Item 'Body for Studio desk*' 'Text').Current.BoundingRectangle
      $scrollId=[Windows.Automation.PropertyCondition]::new([Windows.Automation.AutomationElement]::AutomationIdProperty,'Scroll')
      $reader=$window.FindFirst([Windows.Automation.TreeScope]::Descendants,$scrollId).Current.BoundingRectangle
      if($body.Width/$scale -gt 682 -or $body.Width/$scale -lt 280 -or $body.Left-$reader.Left -lt (15*$scale) -or
          $reader.Right-$body.Right -lt (15*$scale) -or $body.Height/$scale -lt 80){
        throw "Long mail readability at $width pixels, body $body and pane $reader"
      }
      $heights+=($body.Height/$scale)
    }
    if($heights[0] -le $heights[1]){throw 'Long mail did not reflow in the narrower window'}
    Save-Views 'long-mail'
  }finally{[void][FocusProbe]::MoveWindow($proc.MainWindowHandle,[int]$originalRect.X,[int]$originalRect.Y,[int]$originalRect.Width,[int]$originalRect.Height,$true)}
}
Click 'Ответить'
if($newNavigation) {
  Click 'Отмена'
  $null=Find-Item 'Body for Studio desk*' 'Text'
  $null=Find-Item '*Все входящие' 'Button'
  Click 'Ответить'
}
Fill 'Текст письма' 'Sample reply from QA'
Click 'Отправить'
Require-Event 'comms-sent'
$null=Find-Item 'Receipt from fixture' 'Text'
Click '*Написать'
Fill 'Тема' 'Draft from fixture'
Fill 'Текст письма' 'Unsent test note'
Click 'Сохранить черновик'
Require-Event 'comms-draft'
$null=Find-Item 'Draft from fixture' 'Text'
Write-Host 'Combined mail, pagination, partial mailbox error, duplicate message IDs, read-only visibility, owner reply and draft passed'

Click 'Личные сообщения'
if($richChat){
  Click 'New colleague'
  $null=Find-Item 'Начните переписку с New colleague' 'Text'
  $null=Find-Item 'Сообщение' 'Edit'
  Save-Views 'chat-empty'
  Click '*К диалогам'
}
Click 'Team peer'
$null=Find-Item 'A sample from the team' 'Text'
Require-Event 'comms-chat-read'
if($richChat){
  $null=Find-Item 'Original peer note' 'Text'
  foreach($action in 'Редактировать сообщение','Удалить сообщение'){
    if(Find-Item $action 'Button' 1){ throw "Peer message offers $action" }
  }
  (Find-Item 'Форматирование' 'CheckBox').GetCurrentPattern([Windows.Automation.TogglePattern]::Pattern).Toggle()
  Fill 'Сообщение' '**Synthetic team reply**'
  Add-Type -AssemblyName System.Drawing
  $bitmap=[Drawing.Bitmap]::new(160,80)
  try {
    $graphics=[Drawing.Graphics]::FromImage($bitmap)
    try { $graphics.Clear([Drawing.Color]::CornflowerBlue) } finally { $graphics.Dispose() }
    [Windows.Forms.Clipboard]::SetImage($bitmap)
    Click 'Вставить'
  } finally {
    [Windows.Forms.Clipboard]::Clear()
    $bitmap.Dispose()
  }
  $null=New-Item -ItemType File comms-old-compose
  try {
    Click 'Отправить'
    Require-Event 'rich-rollback-404'
    if((Find-Item 'Сообщение' 'Edit').GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).Current.Value -cne '**Synthetic team reply**'){throw 'Unknown rich endpoint cleared the draft on rollback'}
    $null=Find-Item '*.png*' 'Image'
    if(Count-Event 'comms-chat-sent'){throw 'Rich draft fell back to legacy send on rollback'}
  }finally{Remove-Item comms-old-compose -ErrorAction SilentlyContinue}
} else {
  Fill 'Сообщение' 'Synthetic team reply'
}
Click 'Отправить'
Require-Event 'comms-chat-sent'
if($richChat){
  $null=Find-Item 'Synthetic team reply' 'Text'
  Require-Event 'rich-inline-png'
  function Require-ChatImage {
    for($attempt=0;$attempt -lt 60;$attempt++){
      $image=Find-Item '*.png*' 'Image' 1
      if($image -and !$image.Current.IsOffscreen -and $image.Current.BoundingRectangle.Width -gt 1 -and
          $image.Current.BoundingRectangle.Height -gt 1){ return }
      Start-Sleep -Milliseconds 100
    }
    throw 'Sent PNG did not appear inline in the conversation'
  }
  Require-ChatImage
} else {
  $null=Find-Item 'Synthetic team reply' 'Text'
}
Save-Views 'chat'
if($richChat){
  function Require-ChatDraft([string]$expected){
    $editor=Find-Item 'Сообщение' 'Edit'
    if($editor.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).Current.Value -cne $expected){
      throw "Expected chat composer to contain '$expected'"
    }
  }
  function Require-ChatTextGone([string]$name){
    for($attempt=0;$attempt -lt 60;$attempt++){
      if(!(Find-Item $name 'Text' 1)){ return }
      Start-Sleep -Milliseconds 100
    }
    throw "Conversation still shows '$name'"
  }
  Click 'Редактировать сообщение'
  Require-ChatDraft '**Synthetic team reply**'
  Fill 'Сообщение' 'Discard this edit'
  Click 'Отменить'
  Click 'Отменить изменения'
  $null=Find-Item '*Synthetic team reply*' 'Text'
  Click 'Редактировать сообщение'
  Require-ChatDraft '**Synthetic team reply**'
  Fill 'Сообщение' '**Edited team reply**'
  Click 'Сохранить сообщение'
  Require-Event 'rich-edited'
  $null=Find-Item 'Edited team reply' 'Text'
  Require-ChatTextGone '*Synthetic team reply*'
  Require-ChatImage
  Click 'Удалить сообщение'
  Click 'Удалить для всех'
  Require-Event 'rich-deleted'
  Require-ChatTextGone '*Edited team reply*'
  $null=Find-Item 'A sample from the team' 'Text'
  if(Find-Item '*.png*' 'Image' 1){ throw 'Deleted message still shows its attachment' }
  $draft='Keep this draft during peer updates'
  Fill 'Сообщение' $draft
  try {
    $null=New-Item -ItemType File comms-peer-edit
    Click 'Обновить'
    $null=Find-Item 'Revised peer note' 'Text'
    Require-ChatTextGone 'Original peer note'
    Require-ChatDraft $draft
    $null=New-Item -ItemType File comms-peer-delete
    Click 'Обновить'
    Require-Event 'rich-peer-delete-read'
    $null=Find-Item 'A sample from the team' 'Text'
    Require-ChatTextGone 'Revised peer note'
    Require-ChatDraft $draft
    Fill 'Сообщение' ''
  } finally { Remove-Item comms-peer-edit,comms-peer-delete -ErrorAction SilentlyContinue }
}
# Interrupt a real read while a composer has unsaved input. No user message
# may be sent by recovery, and the same editor must remain on the screen.
$sentBefore=Count-Event 'comms-chat-sent'
Fill 'Сообщение' 'Unsent while offline'
$null=New-Item -ItemType File comms-offline
try {
  Click 'Обновить'
  Require-Event 'comms-offline-read'
  $null=Find-Item '*Следующая попытка через*' 'Text'
  $null=Find-Item 'Повторить сейчас'
  $restores=Count-Event 'restored'
  Remove-Item comms-offline
  Click 'Повторить сейчас'
  Require-Event 'restored' ($restores+1)
  $editor=Find-Item 'Сообщение' 'Edit'
  if ($editor.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).Current.Value -ne 'Unsent while offline') {
    throw 'Recovery discarded a local chat draft'
  }
  if ((Count-Event 'comms-chat-sent') -ne $sentBefore) { throw 'Recovery sent a message' }
  if (Find-Item 'Повторить сейчас' 'Button' 1) { throw 'Recovery banner remained visible' }
  Fill 'Сообщение' ''
} finally { Remove-Item comms-offline -ErrorAction SilentlyContinue }
Write-Host 'Network countdown, manual reconnection, unchanged local draft and no automatic send passed'
if($newNavigation){ Fill 'Сообщение' 'Keep this draft while reading a task' }
$taskEvents=Count-Event 'task'
Click '*Paint the moon'
Require-Event 'task' ($taskEvents+1)
$null=Find-Item $labels.copy
if($newNavigation){
  Click '*К переписке'
  $editor=Find-Item 'Сообщение' 'Edit'
  if ($editor.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).Current.Value -ne 'Keep this draft while reading a task') { throw 'Following a task link lost the chat draft' }
  if ((Count-Event 'comms-chat-sent') -ne $sentBefore) { throw 'Opening a linked task sent the chat draft' }
  Fill 'Сообщение' ''
  Click '*Paint the moon'
  $null=Find-Item $labels.copy
  $before=Count-Event 'gallery-file'
  Click 'Просмотр'
  Require-Event 'gallery-file' ($before+1)
  $null=Find-Item '*1 / 1*Sample gallery.png' 'Text'
  $close=Find-Item 'Закрыть'
  $null=(New-Object -ComObject WScript.Shell).AppActivate($proc.Id)
  $close.SetFocus()
  [Windows.Forms.SendKeys]::SendWait('{ESC}')
  Start-Sleep -Milliseconds 400
  if(!(Find-Item 'Просмотр').Current.HasKeyboardFocus){ throw 'Escape did not return keyboard focus to the gallery opener' }
  $caption=Find-Item '*1 / 1*Sample gallery.png' 'Text' 1
  if($caption -and !$caption.Current.IsOffscreen){ throw 'Escape did not close the gallery' }
  Write-Host 'Escape closed the image gallery and returned focus to its opener.'
}
if($richChat){ Save-Views 'comment-editor' }
Fill 'Написать комментарий' 'Unsent sample comment'
Click 'Развернуть редактор'
foreach($name in 'Файлы','Фото','Вставить'){ $null=Find-Item $name }
Click 'Свернуть редактор'
if ((Find-Item 'Написать комментарий' 'Edit').GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).Current.Value -ne 'Unsent sample comment') { throw 'Inline editor lost its draft after collapse' }
Fill 'Написать комментарий' ''
if (Count-Event 'unexpected-comms-call') { throw 'Unexpected communications request' }
if($richChat){
  $attempts=Count-Event 'rich-create-attempt'
  $rejected=Count-Event 'rich-rollback-404'
  $sent=Count-Event 'comms-chat-sent'
  if($rejected -ne 1 -or $sent -ne 1 -or $attempts -ne ($rejected+$sent)){
    throw "Expected one rollback rejection and one explicit successful retry. Requests=$attempts rejected=$rejected sent=$sent"
  }
}
Write-Host 'Personal chat read, send, redisplay and linked task navigation passed'

if($boardFailure){throw $boardFailure}
