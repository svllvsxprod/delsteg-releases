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

$newNavigation = [version]($env:SESSION_TAG.Substring(1)) -ge [version]'0.1.19'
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
  Click '*К проектам'
  $query=Find-Item 'Поиск по проектам' 'Edit'
  if ($query.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).Current.Value -ne 'Orbit') { throw 'Cover reader discarded project search' }
  Fill 'Поиск по проектам' ''
  Click 'Заметки'
  Fill 'Найти' 'Window sample'
  Click 'Изменить'
  Fill 'Текст' 'Edited sample body'
  Click 'Сохранить'
  Require-Event 'note-edited'
  $query=Find-Item 'Найти' 'Edit'
  if ($query.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).Current.Value -ne 'Window sample') { throw 'Editing a note cleared the search' }
  $null=Find-Item 'Edited sample body' 'Text'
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
$null=Find-Item 'Body for Studio desk' 'Text'
Click 'Ответить'
if($newNavigation) {
  Click 'Отмена'
  $null=Find-Item 'Body for Studio desk' 'Text'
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
Click 'Team peer'
$null=Find-Item 'A sample from the team' 'Text'
Require-Event 'comms-chat-read'
Fill 'Сообщение' 'Synthetic team reply'
Click 'Отправить'
Require-Event 'comms-chat-sent'
$null=Find-Item 'Synthetic team reply' 'Text'
Save-Views 'chat'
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
}
Fill 'Написать комментарий' 'Unsent sample comment'
Click 'Развернуть редактор'
foreach($name in 'Файлы','Фото','Вставить'){ $null=Find-Item $name }
Click 'Свернуть редактор'
if ((Find-Item 'Написать комментарий' 'Edit').GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).Current.Value -ne 'Unsent sample comment') { throw 'Inline editor lost its draft after collapse' }
Fill 'Написать комментарий' ''
if (Count-Event 'unexpected-comms-call') { throw 'Unexpected communications request' }
Write-Host 'Personal chat read, send, redisplay and linked task navigation passed'
