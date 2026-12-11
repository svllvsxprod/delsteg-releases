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
if (Find-Item 'Ответить' 'Button' 1) { throw 'Read-only account offers a reply' }
Click '*Все входящие'
Require-Event 'comms-combined' 2
Open-MailRow 'Personal review'
Require-Event 'comms-read-studio'
$null=Find-Item 'Body for Studio desk' 'Text'
Click 'Ответить'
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
$taskEvents=Count-Event 'task'
Click '*Paint the moon'
Require-Event 'task' ($taskEvents+1)
$null=Find-Item $labels.copy
if (Count-Event 'unexpected-comms-call') { throw 'Unexpected communications request' }
Write-Host 'Personal chat read, send, redisplay and linked task navigation passed'
