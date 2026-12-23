Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$script:AppDir = Join-Path $env:LOCALAPPDATA 'AnkiVocabTray'
$script:ConfigFile = Join-Path $script:AppDir 'settings.json'
$script:DiagFile = Join-Path $script:AppDir 'diagnostics.log'
$script:FallbackDiagFile = Join-Path $PSScriptRoot 'diagnostics.log'
$script:IconPath = Join-Path $PSScriptRoot 'AnkiVocabTray.ico'
$script:AppVersion = '1.1.4'
$script:LastChatText = ''
try { if (-not (Test-Path $script:AppDir)) { [void](New-Item -ItemType Directory -Path $script:AppDir -Force) } }
catch { $script:AppDir=$PSScriptRoot; $script:ConfigFile=Join-Path $script:AppDir 'settings.json'; $script:DiagFile=Join-Path $script:AppDir 'diagnostics.log' }
$script:Config = @{ Deck='Vocab_Chinese_Japanese_English'; AnkiUrl='http://localhost:8765'; ChatUrl=''; Browser='Chrome' }
if (Test-Path $script:ConfigFile) {
    try {
        $saved = Get-Content -LiteralPath $script:ConfigFile -Raw | ConvertFrom-Json
        foreach ($name in @('Deck','AnkiUrl','ChatUrl','Browser')) { if ($saved.$name) { $script:Config[$name] = [string]$saved.$name } }
        if ($script:Config.Deck -eq '三语词汇') { $script:Config.Deck='Vocab_Chinese_Japanese_English' }
    } catch { }
}

function Save-Config {
    $script:Config | ConvertTo-Json | Set-Content -LiteralPath $script:ConfigFile -Encoding UTF8
}

function Write-Diagnostic($message) {
    $line="[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'),$message
    try { Add-Content -LiteralPath $script:DiagFile -Value $line -Encoding UTF8; return } catch { }
    if($script:FallbackDiagFile -ne $script:DiagFile){try { Add-Content -LiteralPath $script:FallbackDiagFile -Value $line -Encoding UTF8 } catch { }}
}

function Get-EnglishErrorText($message,$errorType='') {
    $text=[string]$message
    if($text -match 'op_Subtraction'){return 'A control position contained an invalid subtraction expression.'}
    if($text -match 'null 値の式ではメソッドを呼び出せません'){return 'A required window control was unavailable.'}
    if($text -match 'MinimumSize'){return 'The review panel could not be resized.'}
    if($text -match '[\u3040-\u30FF\u3400-\u9FFF]'){
        if($errorType){return "A localized system error occurred ($errorType)."}
        return 'A localized application error occurred.'
    }
    return $text
}

Write-Diagnostic "Application started: version=$script:AppVersion; script=$PSCommandPath; diagnostics=$script:DiagFile"

function Find-VocabularyJson($text) {
    $matches=[regex]::Matches($text,'\{[^{}]*\}')
    for($i=$matches.Count-1;$i -ge 0;$i--){
        try {
            $obj=$matches[$i].Value | ConvertFrom-Json -ErrorAction Stop
            if($null -ne $obj.japanese_word -and $null -ne $obj.japanese_reading -and $null -ne $obj.english_word -and $null -ne $obj.chinese_meaning -and $null -ne $obj.japanese_example -and $null -ne $obj.english_example){return [pscustomobject]@{Data=$obj;Raw=[string]$matches[$i].Value}}
        } catch { }
    }
    return $null
}

function Get-LatestWordTail($text,$expectedWord) {
    $entries=[regex]::Matches([string]$text,'(?m)Word:[ \t]*(?<word>[^\r\n]*)')
    if($entries.Count -eq 0){return $null}
    $latest=$entries[$entries.Count-1]
    $latestWord=$latest.Groups['word'].Value.Trim()
    if($latestWord -ne $expectedWord){return $null}
    $start=$latest.Index+$latest.Length
    $tail=if($start -lt ([string]$text).Length){([string]$text).Substring($start)}else{''}
    return [pscustomobject]@{Word=$latestWord;Text=$tail}
}

function Test-JapaneseHeadword($inputWord,$data) {
    $inputText=([string]$inputWord).Trim()
    $headword=([string]$data.japanese_word).Trim()
    $reading=([string]$data.japanese_reading).Trim()
    if([string]::IsNullOrWhiteSpace($headword)){return $false}
    $kanjiPattern='[\u3400-\u4DBF\u4E00-\u9FFF々〆]'
    $hiraganaPattern='^[\u3041-\u3096\u309D-\u309Fー]+$'
    $inputHasJapanese=[regex]::IsMatch($inputText,'[\u3040-\u30FF\u3400-\u4DBF\u4E00-\u9FFF々〆]')
    if($inputHasJapanese){
        if($headword -ne $inputText){return $false}
        if([regex]::IsMatch($inputText,$kanjiPattern)){return [regex]::IsMatch($reading,$hiraganaPattern)}
        return ([string]::IsNullOrWhiteSpace($reading) -or [regex]::IsMatch($reading,$hiraganaPattern))
    }
    if([regex]::IsMatch($headword,$kanjiPattern)){return [regex]::IsMatch($reading,$hiraganaPattern)}
    return [regex]::IsMatch($headword,'[\u30A1-\u30FA\u30FD-\u30FFー]')
}

function New-Label($text,$x,$y,$width=100) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text=$text; $l.Location=New-Object System.Drawing.Point($x,$y); $l.Size=New-Object System.Drawing.Size($width,24)
    return $l
}
function New-TextBox($x,$y,$width,$height=26,$multi=$false) {
    $t=New-Object System.Windows.Forms.TextBox; $t.Location=New-Object System.Drawing.Point($x,$y); $t.Size=New-Object System.Drawing.Size($width,$height); $t.Multiline=$multi
    if ($multi) { $t.ScrollBars='Vertical' }
    return $t
}
function Show-Settings {
    $f=New-Object System.Windows.Forms.Form; $f.Text='Anki Vocab Settings'; $f.Size=New-Object System.Drawing.Size(520,360); $f.StartPosition='CenterScreen'; $f.FormBorderStyle='FixedDialog'; $f.MaximizeBox=$false
    $items=@(@('AnkiConnect URL','AnkiUrl',35),@('Target deck','Deck',78),@('Dedicated ChatGPT chat URL','ChatUrl',121))
    $boxes=@{}
    foreach($it in $items){ $f.Controls.Add((New-Label $it[0] 18 $it[2] 125)); $b=New-TextBox 145 $it[2] 340; $b.Text=$script:Config[$it[1]]; $f.Controls.Add($b); $boxes[$it[1]]=$b }
    $f.Controls.Add((New-Label 'Browser' 18 164 125))
    $browser=New-Object System.Windows.Forms.ComboBox; $browser.Location=New-Object System.Drawing.Point(145,164); $browser.Size=New-Object System.Drawing.Size(180,26); $browser.DropDownStyle='DropDownList'; [void]$browser.Items.Add('Chrome'); [void]$browser.Items.Add('Edge'); $browser.SelectedItem=$script:Config.Browser; if(-not $browser.SelectedItem){$browser.SelectedIndex=0}; $f.Controls.Add($browser)
    $hint=New-Label 'A separate browser profile opens. Sign in there. Use a new chat with the latest setup prompt, then save its URL above.' 18 202 470; $hint.ForeColor=[System.Drawing.Color]::DimGray; $f.Controls.Add($hint)
    $save=New-Object System.Windows.Forms.Button; $save.Text='Save'; $save.Location=New-Object System.Drawing.Point(360,265); $save.Size=New-Object System.Drawing.Size(125,32)
    $save.Add_Click({
        foreach($key in $boxes.Keys){$script:Config[$key]=$boxes[$key].Text.Trim()}
        $script:Config.Browser=[string]$browser.SelectedItem
        try { Save-Config; $f.Close() }
        catch { [System.Windows.Forms.MessageBox]::Show("Could not save settings:`r`n$($_.Exception.Message)",'Settings Error') | Out-Null }
    }); $f.Controls.Add($save)
    [void]$f.ShowDialog()
}

function Invoke-Anki($action,$params=@{}) {
    $timer=[System.Diagnostics.Stopwatch]::StartNew()
    Write-Diagnostic "AnkiConnect request started: action=$action"
    $json=@{action=$action;version=6;params=$params} | ConvertTo-Json -Depth 12 -Compress
    $body=[System.Text.Encoding]::UTF8.GetBytes($json)
    try { $response=Invoke-RestMethod -Uri $script:Config.AnkiUrl -Method Post -ContentType 'application/json; charset=utf-8' -Body $body -TimeoutSec 6 }
    catch { $errorText=Get-EnglishErrorText $_.Exception.Message $_.Exception.GetType().Name; Write-Diagnostic "AnkiConnect request failed: action=$action; elapsed=$([int]$timer.Elapsed.TotalMilliseconds)ms; error=$errorText"; throw $errorText }
    if ($response.error) { $errorText=Get-EnglishErrorText $response.error 'AnkiConnect'; Write-Diagnostic "AnkiConnect returned an error: action=$action; elapsed=$([int]$timer.Elapsed.TotalMilliseconds)ms; error=$errorText"; throw $errorText }
    Write-Diagnostic "AnkiConnect request completed: action=$action; elapsed=$([int]$timer.Elapsed.TotalMilliseconds)ms"
    return $response.result
}

function Add-VocabularyNote($word,$zh,$ja,$en,$example,$japaneseWord,$japaneseReading) {
    $decks=Invoke-Anki 'deckNames'
    if ($decks -notcontains $script:Config.Deck) { [void](Invoke-Anki 'createDeck' @{deck=$script:Config.Deck}) }
    $model='Vocab_Compact_v2'
    $models=Invoke-Anki 'modelNames'
    $ruby='<div class="jp-word">{{#JapaneseWord}}<ruby>{{JapaneseWord}}{{#JapaneseReading}}<rt>{{JapaneseReading}}</rt>{{/JapaneseReading}}</ruby>{{/JapaneseWord}}</div>'
    $front=$ruby+'<div class="word">{{Word}}</div>'
    $back=$ruby+'<div class="word">{{Word}}</div><div class="example japanese">{{JapaneseExample}}</div><div class="example english">{{EnglishExample}}</div><div class="meaning">{{ChineseMeaning}}</div>'
    $css='.card { font-family: Arial, "Noto Sans CJK JP", sans-serif; font-size: 20px; text-align: center; color: #20242b; background: #fff; padding: 24px 22px; line-height: 1.55; } .jp-word { font-size: 24px; line-height: 1.3; text-align: center; margin: 0 0 6px; } .jp-word rt { font-size: 60%; color: #747b85; } .word { font-size: 38px; line-height: 1.2; font-weight: 700; text-align: center; margin: 12px 0 28px; } .example { max-width: 680px; margin: 18px auto; text-align: left; } .japanese { font-size: 22px; } .english { font-size: 19px; color: #454c56; } .meaning { max-width: 680px; margin: 32px auto 0; padding-top: 12px; border-top: 1px solid #d9dde3; color: #747b85; font-size: 14px; text-align: left; }'
    if ($models -notcontains $model) {
        $fields=@('Word','JapaneseWord','JapaneseReading','ChineseMeaning','JapaneseExample','EnglishExample')
        $templates=@(@{Name='Vocabulary Card';Front=$front;Back=$back})
        [void](Invoke-Anki 'createModel' @{modelName=$model;inOrderFields=$fields;cardTemplates=$templates;css=$css})
    } else {
        $modelFields=Invoke-Anki 'modelFieldNames' @{modelName=$model}
        foreach($newField in @('JapaneseWord','JapaneseReading')){if($modelFields -notcontains $newField){[void](Invoke-Anki 'modelFieldAdd' @{modelName=$model;fieldName=$newField});$modelFields+=@($newField)}}
        if($modelFields.Count -gt 0 -and $modelFields[0] -ne 'Word'){[void](Invoke-Anki 'modelFieldReposition' @{modelName=$model;fieldName='Word';index=0});Write-Diagnostic 'Moved Word to the first note field so every card has a non-empty primary field.'}
        $templateMap=Invoke-Anki 'modelTemplates' @{modelName=$model}
        $templateName='Vocabulary Card'
        if(-not ($templateMap.PSObject.Properties.Name -contains $templateName)){$templateName=@($templateMap.PSObject.Properties.Name)[0]}
        [void](Invoke-Anki 'updateModelTemplates' @{model=@{name=$model;templates=@{$templateName=@{Front=$front;Back=$back}}}})
        [void](Invoke-Anki 'updateModelStyling' @{model=@{name=$model;css=$css}})
    }
    $note=@{deckName=$script:Config.Deck;modelName=$model;fields=@{JapaneseWord=$japaneseWord;JapaneseReading=$japaneseReading;Word=$word;ChineseMeaning=$zh;JapaneseExample=$ja;EnglishExample=$en};tags=@('VocabTray');options=@{allowDuplicate=$false;duplicateScope='deck';duplicateScopeOptions=@{deckName=$script:Config.Deck;checkChildren=$false;checkAllModels=$true}}}
    $canAdd=@(Invoke-Anki 'canAddNotes' @{notes=@($note)})
    if($canAdd.Count -eq 0 -or -not [bool]$canAdd[0]){throw "Duplicate entry: '$word' already exists in deck '$($script:Config.Deck)'. No card was added."}
    Write-Diagnostic "Duplicate check passed: deck=$($script:Config.Deck); word=$word"
    [void](Invoke-Anki 'addNote' @{note=$note})
}

function Get-BrowserExe {
    if ($script:Config.Browser -eq 'Edge') {
        $candidates=@((Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application\msedge.exe'),(Join-Path $env:ProgramFiles 'Microsoft\Edge\Application\msedge.exe'))
    } else {
        $candidates=@((Join-Path $env:ProgramFiles 'Google\Chrome\Application\chrome.exe'),(Join-Path ${env:ProgramFiles(x86)} 'Google\Chrome\Application\chrome.exe'),(Join-Path $env:LOCALAPPDATA 'Google\Chrome\Application\chrome.exe'))
    }
    foreach($candidate in $candidates){if($candidate -and (Test-Path $candidate)){return $candidate}}
    throw "$($script:Config.Browser) is not installed or its executable could not be found."
}

function Open-ControlledBrowser($url) {
    $base='http://127.0.0.1:19332'
    $version=$null
    try { $version=Invoke-RestMethod "$base/json/version" -TimeoutSec 1 } catch { }
    if($version){
        if(($script:Config.Browser -eq 'Edge' -and $version.Browser -notmatch 'Edg') -or ($script:Config.Browser -eq 'Chrome' -and $version.Browser -notmatch 'Chrome')){throw 'Another browser is using the automation session. Close the browser opened by this tool and try again.'}
        $pages=Invoke-RestMethod "$base/json" -TimeoutSec 2
        if(@($pages | Where-Object { $_.type -eq 'page' -and $_.url.TrimEnd('/') -eq $url.TrimEnd('/') }).Count -gt 0){return}
        $encodedUrl=[Uri]::EscapeDataString($url)
        try { [void](Invoke-RestMethod "$base/json/new?$encodedUrl" -Method Put -TimeoutSec 3); return }
        catch { throw 'The dedicated browser is running, but it could not open a new ChatGPT tab.' }
    }
    $exe=Get-BrowserExe; $profile=Join-Path $script:AppDir ("browser-"+$script:Config.Browser.ToLower())
    $args=@('--remote-debugging-port=19332',"--user-data-dir=`"$profile`"",'--no-first-run','--no-default-browser-check',"`"$url`"")
    Start-Process -FilePath $exe -ArgumentList $args | Out-Null
    for($i=0;$i -lt 50;$i++){Start-Sleep -Milliseconds 200;try{$null=Invoke-RestMethod "$base/json/version" -TimeoutSec 1;return}catch{}}
    throw 'Could not start browser automation. Close the dedicated browser window and try again.'
}

function Get-CdpPage($targetUrl) {
    $pages=Invoke-RestMethod 'http://127.0.0.1:19332/json' -TimeoutSec 3
    $page=@($pages | Where-Object { $_.type -eq 'page' -and $_.url.TrimEnd('/') -eq $targetUrl.TrimEnd('/') } | Select-Object -First 1)
    if($page.Count -eq 0){$page=@($pages | Where-Object { $_.type -eq 'page' -and $_.url -match 'chatgpt\.com' } | Select-Object -First 1)}
    if($page.Count -eq 0){throw 'Dedicated ChatGPT tab not found. Open ChatGPT and sign in first.'}
    return $page[0]
}

function Invoke-Cdp($ws,$method,$params=@{},$timeoutMs=2500) {
    $script:CdpId++
    $id=$script:CdpId
    $json=@{id=$id;method=$method;params=$params}|ConvertTo-Json -Depth 10 -Compress
    $bytes=[System.Text.Encoding]::UTF8.GetBytes($json)
    $segment=New-Object System.ArraySegment[byte] -ArgumentList (,$bytes)
    $cts=New-Object System.Threading.CancellationTokenSource; $cts.CancelAfter($timeoutMs)
    try {
        [void]$ws.SendAsync($segment,[System.Net.WebSockets.WebSocketMessageType]::Text,$true,$cts.Token).GetAwaiter().GetResult()
        while($true){
            $buffer=New-Object byte[] 65536; $mem=New-Object System.IO.MemoryStream
            do { $part=New-Object System.ArraySegment[byte] -ArgumentList (,$buffer); $recv=$ws.ReceiveAsync($part,$cts.Token).GetAwaiter().GetResult(); if($recv.Count){$mem.Write($buffer,0,$recv.Count)} } while(-not $recv.EndOfMessage)
            if($recv.MessageType -eq [System.Net.WebSockets.WebSocketMessageType]::Close){throw 'The browser connection was closed.'}
            $msg=[System.Text.Encoding]::UTF8.GetString($mem.ToArray())|ConvertFrom-Json
            if($msg.id -eq $id){if($msg.error){throw $msg.error.message};return $msg.result}
        }
    } catch [System.OperationCanceledException] { throw "Timed out waiting for the browser response to $method." }
    finally { $cts.Dispose() }
}

function Invoke-CdpJs($ws,$expression,$timeoutMs=2500) {
    $r=Invoke-Cdp $ws 'Runtime.evaluate' @{expression=$expression;returnByValue=$true;awaitPromise=$true} $timeoutMs
    if($r.exceptionDetails){throw $r.exceptionDetails.text}
    return $r.result.value
}

function Invoke-ChatGPTWord($word,$status,$form,$onSent,$onSentContext,$forceNew=$false) {
    if(-not $script:Config.ChatUrl){throw 'Save the URL of your initialized ChatGPT chat in Settings first.'}
    $script:LastChatText='';$script:LastCaptureSource='none'
    Write-Diagnostic "Vocabulary request started: browser=$($script:Config.Browser); word=$word"
    $status.Text='Connecting to the ChatGPT browser…';$form.Refresh();[System.Windows.Forms.Application]::DoEvents()
    Open-ControlledBrowser $script:Config.ChatUrl
    $page=Get-CdpPage $script:Config.ChatUrl
    $ws=New-Object System.Net.WebSockets.ClientWebSocket
    $connectCts=New-Object System.Threading.CancellationTokenSource; $connectCts.CancelAfter(8000)
    try { $ws.ConnectAsync([Uri]$page.webSocketDebuggerUrl,$connectCts.Token).GetAwaiter().GetResult() }
    catch [System.OperationCanceledException] { $ws.Dispose(); throw 'Timed out connecting to the ChatGPT browser tab.' }
    finally { $connectCts.Dispose() }
    try {
        [void](Invoke-Cdp $ws 'Runtime.enable')
        if($page.url.TrimEnd('/') -ne $script:Config.ChatUrl.TrimEnd('/')){[void](Invoke-Cdp $ws 'Page.navigate' @{url=$script:Config.ChatUrl})}
        $ready=$false
        for($i=0;$i -lt 60;$i++){
            $ready=Invoke-CdpJs $ws "!!(document.querySelector('#prompt-textarea') || document.querySelector('textarea') || document.querySelector('[contenteditable=true]'))"
            if($ready){break}; $status.Text='Waiting for ChatGPT…'; [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Seconds 1
        }
        if(-not $ready){throw 'ChatGPT input box not found. Make sure you are signed in and the chat is ready.'}
        $status.Text='Preparing the word…';$form.Refresh()
        $beforeJson=Invoke-CdpJs $ws "(()=>{const m=document.querySelector('main');const t=m?[...m.querySelectorAll('[data-testid^=conversation-turn-]')]:[];const recent=t.slice(-4);const rt=recent.map(x=>x.innerText).join('\n');const a=recent.flatMap(x=>[...x.querySelectorAll('[data-message-author-role=assistant]')]);const allA=m?[...m.querySelectorAll('[data-message-author-role=assistant]')]:[];return JSON.stringify({turnCount:t.length,recentText:rt,lastTurnText:recent.length?recent[recent.length-1].innerText:'',assistantText:a.length?a[a.length-1].innerText:(allA.length?allA[allA.length-1].innerText:''),mainTail:m?m.innerText.slice(-3000):''})})()"
        $beforeState=$beforeJson | ConvertFrom-Json
        $beforeAssistantText=[string]$beforeState.assistantText
        $beforeRecentText=[string]$beforeState.recentText
        $beforeLastTurnText=[string]$beforeState.lastTurnText
        $beforeMainTail=[string]$beforeState.mainTail
        $beforeTurnCount=[int]$beforeState.turnCount
        $requestText="Word: $word"
        Write-Diagnostic "Latest conversation baseline captured: turnCount=$beforeTurnCount; recentChars=$($beforeRecentText.Length); pageTailChars=$($beforeMainTail.Length)"
        $existingTurn=Get-LatestWordTail $beforeMainTail $word
        if(-not $forceNew -and $null -ne $existingTurn){
            $existingAnswer=Find-VocabularyJson $existingTurn.Text
            if($null -ne $existingAnswer -and (Test-JapaneseHeadword $word $existingAnswer.Data)){
                $script:LastChatText=$existingAnswer.Raw
                Write-Diagnostic "Reusing the existing latest answer: word=$word; chars=$($existingAnswer.Raw.Length)"
                if($onSent){& $onSent $onSentContext}
                return $existingAnswer.Data
            }
            if($null -ne $existingAnswer){Write-Diagnostic "Skipped cached answer because Japanese headword or kana reading did not validate: word=$word"}
        }
        $sendText=$requestText
        if($forceNew){$sendText+="`nRegenerate the complete vocabulary JSON for this input. Provide a Japanese equivalent in JapaneseWord. For English input, if JapaneseWord has no kanji it must contain katakana; if it has kanji, provide a non-empty all-hiragana JapaneseReading. For Japanese input, repeat the input exactly and include a hiragana reading when it has kanji."}
        $requestJson=ConvertTo-Json -InputObject $sendText -Compress
        [void](Invoke-CdpJs $ws "(()=>{const e=document.querySelector('#prompt-textarea')||document.querySelector('textarea')||document.querySelector('[contenteditable=true]');if(!e)return false;e.focus();e.click();return true})()")
        [void](Invoke-Cdp $ws 'Input.insertText' @{text=$sendText})
        $composerJson=Invoke-CdpJs $ws "(()=>{const e=document.querySelector('#prompt-textarea')||document.querySelector('textarea')||document.querySelector('[contenteditable=true]');return JSON.stringify({found:!!e,text:e?(e.value||e.innerText||e.textContent||''):''})})()"
        $composer=$composerJson|ConvertFrom-Json
        if(-not $composer.found){throw 'ChatGPT input box disappeared before the word could be entered.'}
        if(-not ([string]$composer.text).Contains($requestText)){
            $fallbackJs="(()=>{const e=document.querySelector('#prompt-textarea')||document.querySelector('textarea')||document.querySelector('[contenteditable=true]');if(!e)return false;e.focus();const v=$requestJson;if(e.isContentEditable){e.textContent=v;e.dispatchEvent(new InputEvent('input',{bubbles:true,inputType:'insertText',data:v}))}else{const p=e.tagName==='TEXTAREA'?HTMLTextAreaElement.prototype:HTMLInputElement.prototype;Object.getOwnPropertyDescriptor(p,'value').set.call(e,v);e.dispatchEvent(new Event('input',{bubbles:true}))}return true})()"
            [void](Invoke-CdpJs $ws $fallbackJs)
        }
        $verifiedJson=Invoke-CdpJs $ws "(()=>{const e=document.querySelector('#prompt-textarea')||document.querySelector('textarea')||document.querySelector('[contenteditable=true]');return JSON.stringify({found:!!e,text:e?(e.value||e.innerText||e.textContent||''):''})})()"
        $verified=$verifiedJson|ConvertFrom-Json
        $script:LastChatText="Composer text before send: $($verified.text)"
        if(-not $verified.found -or -not ([string]$verified.text).Contains($sendText)){throw 'The word could not be placed in the ChatGPT input box. Nothing was sent.'}
        $waitSeconds=25
        $answerTimer=[System.Diagnostics.Stopwatch]::StartNew()
        $status.Text="Sending word… confirming delivery 0 / $waitSeconds sec";$form.Refresh();Write-Diagnostic "Send action starting: word=$word; timeout=${waitSeconds}s"
        $sendLeft=[Math]::Max(100,[int](($waitSeconds-$answerTimer.Elapsed.TotalSeconds)*1000))
        $sendClicked=Invoke-CdpJs $ws "(()=>{const e=document.querySelector('#prompt-textarea')||document.querySelector('textarea')||document.querySelector('[contenteditable=true]');if(!e)return false;const f=e.closest('form');const b=document.querySelector('button[data-testid=send-button]')||(f&&f.querySelector('button[type=submit]'));if(!b||b.disabled)return false;b.click();return true})()" $sendLeft
        Write-Diagnostic "Send button action returned: clicked=$sendClicked; elapsed=$([int]$answerTimer.Elapsed.TotalSeconds)s"
        if(-not $sendClicked){
            $sendLeft=[Math]::Max(100,[int](($waitSeconds-$answerTimer.Elapsed.TotalSeconds)*1000))
            [void](Invoke-Cdp $ws 'Input.dispatchKeyEvent' @{type='keyDown';key='Enter';code='Enter';windowsVirtualKeyCode=13} $sendLeft)
            $sendLeft=[Math]::Max(100,[int](($waitSeconds-$answerTimer.Elapsed.TotalSeconds)*1000))
            [void](Invoke-Cdp $ws 'Input.dispatchKeyEvent' @{type='keyUp';key='Enter';code='Enter';windowsVirtualKeyCode=13} $sendLeft)
        }
        $submitted=$false;$confirmationMode=''
        while($answerTimer.Elapsed.TotalSeconds -lt $waitSeconds){
            $sendLeft=[Math]::Max(100,[int](($waitSeconds-$answerTimer.Elapsed.TotalSeconds)*1000))
            $sendStateJson=Invoke-CdpJs $ws "(()=>{const e=document.querySelector('#prompt-textarea')||document.querySelector('textarea')||document.querySelector('[contenteditable=true]');return JSON.stringify({value:e?(e.value||e.innerText||e.textContent||''):''})})()" $sendLeft
            $sendState=$sendStateJson|ConvertFrom-Json
            $composerEmpty=[string]::IsNullOrWhiteSpace([string]$sendState.value)
            if($composerEmpty){$submitted=$true;$confirmationMode='composer cleared after verified send';break}
            $remaining=[Math]::Max(0,$waitSeconds-[int]$answerTimer.Elapsed.TotalSeconds)
            $status.Text="Sending word… confirming delivery $remaining / $waitSeconds sec";$form.Refresh()
            [System.Windows.Forms.Application]::DoEvents();Start-Sleep -Milliseconds 250
        }
        if(-not $submitted){$script:LastChatText="Composer still contains: $($sendState.value)";Write-Diagnostic "Send confirmation timed out: composerChars=$([string]$sendState.value.Length)";throw "The word was entered, but ChatGPT did not clear the input to confirm sending within $waitSeconds seconds."}
        Write-Diagnostic "Send confirmed: mode=$confirmationMode; elapsed=$([int]$answerTimer.Elapsed.TotalSeconds)s"
        $script:LastChatText=''
        if($onSent){& $onSent $onSentContext}
        $status.Text='Waiting for ChatGPT response…'; $form.Refresh()
        $stable=0;$last='';$answer=$null;$lastCount=0;$responseSeen=$false;$latestState=$null;$candidateLogged=$false
        while($answerTimer.Elapsed.TotalSeconds -lt $waitSeconds){
            [System.Windows.Forms.Application]::DoEvents()
            $msLeft=[Math]::Max(100,[int](($waitSeconds-$answerTimer.Elapsed.TotalSeconds)*1000))
            try { $json=Invoke-CdpJs $ws "(()=>{const m=document.querySelector('main');const t=m?[...m.querySelectorAll('[data-testid^=conversation-turn-]')]:[];const recent=t.slice(-4);const rt=recent.map(x=>x.innerText).join('\n');const a=recent.flatMap(x=>[...x.querySelectorAll('[data-message-author-role=assistant]')]);const allA=m?[...m.querySelectorAll('[data-message-author-role=assistant]')]:[];return JSON.stringify({turnCount:t.length,recentText:rt,lastTurnText:recent.length?recent[recent.length-1].innerText:'',assistantText:a.length?a[a.length-1].innerText:(allA.length?allA[allA.length-1].innerText:''),mainTail:m?m.innerText.slice(-3000):''})})()" $msLeft }
            catch { if($answerTimer.Elapsed.TotalSeconds -ge ($waitSeconds-0.5)){break}; throw }
            $state=$json|ConvertFrom-Json;$latestState=$state
            $assistantText=[string]$state.assistantText
            $recentText=[string]$state.recentText
            $turnFresh=($recentText -and ($recentText -ne $beforeRecentText -or [int]$state.turnCount -gt $beforeTurnCount))
            $assistantFresh=($assistantText -and $assistantText -ne $beforeAssistantText)
            $parseText='';$isNew=$false
            if($assistantFresh){
                $parseText=$assistantText;$script:LastCaptureSource='assistant';$isNew=$true
            }elseif($turnFresh){
                # Inspect only the four newest conversation turns, not the entire chat history.
                $promptIndex=$recentText.LastIndexOf($requestText)
                if($promptIndex -ge 0){
                    $parseText=$recentText.Substring($promptIndex+$requestText.Length)
                    if(-not [string]::IsNullOrWhiteSpace($parseText)){$isNew=$true;$script:LastCaptureSource='latest-four-turns'}
                }elseif($assistantText){
                    $parseText=$assistantText;$isNew=$true;$script:LastCaptureSource='latest-assistant-turn'
                }
            }
            if(-not $isNew){
                $mainTail=[string]$state.mainTail
                $latestTurn=Get-LatestWordTail $mainTail $word
                if($null -ne $latestTurn){
                    $tailText=[string]$latestTurn.Text
                    if(-not [string]::IsNullOrWhiteSpace($tailText) -and $mainTail -ne $beforeMainTail){$parseText=$tailText;$isNew=$true;$script:LastCaptureSource='latest-page-tail'}
                }
            }
            $lastCount=$parseText.Length
            $parsed=Find-VocabularyJson $parseText
            if($isNew -and -not $responseSeen){
                $responseSeen=$true
                Write-Diagnostic "New post-send text detected: source=$script:LastCaptureSource; turnCount=$($state.turnCount); recentChars=$($recentText.Length); chars=$lastCount; elapsed=$([int]$answerTimer.Elapsed.TotalSeconds)s"
                $status.Text='Response received. Checking the vocabulary format…';$form.Refresh()
            }
            if($isNew -and $null -ne $parsed){
                $candidate=$parsed.Raw
                $script:LastChatText=$candidate
                $lastCount=$candidate.Length
                if(-not $candidateLogged){Write-Diagnostic "Vocabulary JSON candidate found: source=$script:LastCaptureSource; chars=$($candidate.Length)";$candidateLogged=$true}
                if($candidate -eq $last){$stable++}else{$stable=0};$last=$candidate
                if($stable -ge 2){$answer=$parsed.Data;break}
            }else{
                if($parseText.Length -gt 600){$script:LastChatText=$parseText.Substring([Math]::Max(0,$parseText.Length-600))}else{$script:LastChatText=$parseText}
                $stable=0
            }
            $remaining=[Math]::Max(0,$waitSeconds-[int]$answerTimer.Elapsed.TotalSeconds)
            $status.Text="Waiting for ChatGPT response… $remaining / $waitSeconds sec";$form.Refresh()
            Start-Sleep -Milliseconds 400
        }
        if(-not $answer){
            Write-Diagnostic "No valid vocabulary answer after $waitSeconds seconds: responseDetected=$responseSeen; source=$script:LastCaptureSource; baselineTurnCount=$beforeTurnCount; latestTurnCount=$($latestState.turnCount); baselineRecentChars=$($beforeRecentText.Length); latestRecentChars=$([string]$latestState.recentText.Length); capturedLength=$lastCount; latestTurn=$([string]$latestState.lastTurnText); capturedText=$script:LastChatText"
            if($responseSeen){throw "ChatGPT text was captured, but no complete vocabulary JSON was recognized within $waitSeconds seconds (source: $script:LastCaptureSource, response length: $lastCount)."}
            throw "No new ChatGPT response was detected within $waitSeconds seconds. The word was sent, but the reply was not captured."
        }
        Write-Diagnostic "Recognized response: word=$word; chars=$($script:LastChatText.Length); elapsed=$([int]$answerTimer.Elapsed.TotalSeconds)s"
        return $answer
    } finally { $ws.Dispose() }
}

function Copy-InitPrompt {
    $prompt=@'
You are my English/Japanese vocabulary card assistant. I will send one English or Japanese word at a time. Always provide a natural Japanese equivalent in japanese_word. For English input, never leave japanese_word empty: if the Japanese equivalent contains no kanji, it MUST contain at least one katakana character; if it contains kanji, japanese_reading MUST be a non-empty hiragana reading. For Japanese input, repeat the original headword exactly; if it contains kanji, japanese_reading MUST be a non-empty hiragana reading. For Japanese input without kanji, leave japanese_reading empty. Give one English headword, one concise Chinese meaning, one natural Japanese example sentence, and one natural English example sentence. Do not add readings to either example sentence. Keep the meaning short and useful for a vocabulary card. Make both examples use the English headword's sense.

For each word, return exactly one JSON object with no Markdown fences or extra commentary. Use these exact keys: japanese_word, japanese_reading, english_word, chinese_meaning, japanese_example, english_example.
{"japanese_word":"コーヒー","japanese_reading":"","english_word":"coffee","chinese_meaning":"咖啡","japanese_example":"朝はコーヒーを一杯飲みます。","english_example":"I drink a cup of coffee in the morning."}
'@
    [System.Windows.Forms.Clipboard]::SetText($prompt.Trim())
    $notify.ShowBalloonTip(2500,'Setup prompt copied','Open ChatGPT separately, then paste and send the prompt in a dedicated chat.', [System.Windows.Forms.ToolTipIcon]::Info)
}

function Open-ChatGPT {
    Open-ControlledBrowser 'https://chatgpt.com/'
}

function Create-DesktopShortcut {
    $launcher=Join-Path $PSScriptRoot 'Start Anki Vocab Tray.vbs'
    $desktop=[Environment]::GetFolderPath([Environment+SpecialFolder]::DesktopDirectory)
    $shortcutPath=Join-Path $desktop 'Anki Vocab Tray.lnk'
    $shell=New-Object -ComObject WScript.Shell
    $shortcut=$shell.CreateShortcut($shortcutPath)
    $shortcut.TargetPath=Join-Path $env:WINDIR 'System32\wscript.exe'
    $shortcut.Arguments='"'+$launcher+'"'
    $shortcut.WorkingDirectory=$PSScriptRoot
    $shortcut.IconLocation="$script:IconPath,0"
    $shortcut.Description='Anki Vocab Tray'
    $shortcut.Save()
    $notify.ShowBalloonTip(3000,'Shortcut created','Anki Vocab Tray shortcut added to your desktop.',[System.Windows.Forms.ToolTipIcon]::Info)
}

function Expand-EntryPanel($form,$wordBox,$generateButton,$fields,$detailControls,$status,$errorText,$copyError,$addButton,$regenerateButton,$skipButton) {
    $expandedWidth=[Math]::Max(480,$form.ClientSize.Width)
    Write-Diagnostic "Expanding review panel: formType=$($form.GetType().FullName); currentClientSize=$($form.ClientSize.Width)x$($form.ClientSize.Height)"
    $form.ClientSize=New-Object System.Drawing.Size($expandedWidth,670)
    $wordBox.Width=$expandedWidth-40;$generateButton.Location=[System.Drawing.Point]::new(($expandedWidth - 130),80)
    foreach($fieldBox in $fields.Values){$fieldBox.Width=$expandedWidth-40}
    $status.Location=New-Object System.Drawing.Point(20,120);$status.Width=$expandedWidth-40
    $errorText.Location=New-Object System.Drawing.Point(20,565);$errorText.Width=$expandedWidth-40
    $copyError.Location=New-Object System.Drawing.Point(20,620);$skipButton.Location=[System.Drawing.Point]::new(($expandedWidth - 300),620);$regenerateButton.Location=[System.Drawing.Point]::new(($expandedWidth - 230),620);$addButton.Location=[System.Drawing.Point]::new(($expandedWidth - 130),620)
    $form.SuspendLayout()
    foreach($control in $detailControls){$control.Visible=$true}
    foreach($control in $detailControls){$control.BringToFront()}
    $fields['JapaneseWord'].Text='Waiting for ChatGPT…';$fields['JapaneseReading'].Text='';$fields['Word'].Text='Waiting for ChatGPT…';$fields['Japanese'].Text='Waiting for ChatGPT…';$fields['English'].Text='Waiting for ChatGPT…';$fields['Chinese'].Text='Waiting for ChatGPT…'
    $status.Visible=$true;$status.Text='Word sent. Waiting for response…';$status.ForeColor=[System.Drawing.Color]::DimGray
    $addButton.Visible=$false;$regenerateButton.Visible=$false;$skipButton.Visible=$false;$errorText.Visible=$false;$copyError.Visible=$false
    $form.ResumeLayout($true);$form.PerformLayout();$form.Refresh();[System.Windows.Forms.Application]::DoEvents()
}

function Reset-EntryPanel($form,$wordBox,$generateButton,$fields,$detailControls,$status,$errorText,$copyError,$addButton,$regenerateButton,$skipButton) {
    $form.SuspendLayout()
    foreach($control in $detailControls){$control.Visible=$false}
    foreach($fieldBox in $fields.Values){$fieldBox.Text=''}
    $wordBox.Text='';$wordBox.Width=440
    $generateButton.Location=[System.Drawing.Point]::new(350,80);$generateButton.Enabled=$true
    $addButton.Visible=$false;$addButton.Enabled=$true;$regenerateButton.Visible=$false;$regenerateButton.Enabled=$true;$skipButton.Visible=$false;$skipButton.Enabled=$true
    $errorText.Text='';$errorText.Visible=$false;$copyError.Visible=$false
    $status.Location=[System.Drawing.Point]::new(20,120);$status.Width=440;$status.Text='';$status.Visible=$false;$status.ForeColor=[System.Drawing.Color]::DimGray
    $form.ClientSize=[System.Drawing.Size]::new(480,120)
    $form.ResumeLayout($true);$form.PerformLayout();$form.Refresh();[void]$form.Activate();$wordBox.Focus()
}

function Show-Entry {
    $f=New-Object System.Windows.Forms.Form; $f.Text='Add Vocabulary Card'; $f.Size=New-Object System.Drawing.Size(500,165); $f.ClientSize=New-Object System.Drawing.Size(480,120); $f.StartPosition='CenterScreen'; $f.TopMost=$true; $f.FormBorderStyle='SizableToolWindow'; $f.MaximizeBox=$false; $f.MinimumSize=New-Object System.Drawing.Size(430,165)
    $f.Controls.Add((New-Label 'Enter an English or Japanese word' 20 18 340))
    $word=New-TextBox 20 46 440; $word.Anchor=[System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right; $f.Controls.Add($word)
    $gen=New-Object System.Windows.Forms.Button; $gen.Text='Generate'; $gen.Location=New-Object System.Drawing.Point(350,80); $gen.Size=New-Object System.Drawing.Size(110,32); $gen.Anchor=[System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Right; $f.Controls.Add($gen)
    $fields=@{}
    $spec=@(@('Japanese headword','JapaneseWord',150),@('Kana reading','JapaneseReading',208),@('English headword','Word',266),@('Japanese example','Japanese',324),@('English example','English',401),@('Chinese meaning','Chinese',478))
    $detailControls=New-Object System.Collections.ArrayList
    foreach($s in $spec){$l=New-Label $s[0] 20 $s[2] 200;$multi=@('Japanese','English','Chinese') -contains $s[1];$height=if($s[1] -eq 'Chinese'){30}elseif($multi){48}else{28};$b=New-TextBox 20 ($s[2]+25) 440 $height $multi;$l.Anchor=[System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Left;$b.Anchor=[System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right;$l.Visible=$false;$b.Visible=$false;[void]$f.Controls.Add($l);[void]$f.Controls.Add($b);[void]$detailControls.Add($l);[void]$detailControls.Add($b);$fields[$s[1]]=$b}
    $status=New-Label 'Generated content will appear here for review.' 20 120 440; $status.ForeColor=[System.Drawing.Color]::DimGray; $status.Visible=$false; $status.Anchor=[System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right; $f.Controls.Add($status)
    $errorText=New-TextBox 20 565 440 48 $true; $errorText.ReadOnly=$true; $errorText.Visible=$false; $errorText.ScrollBars='Vertical'; $errorText.Anchor=[System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right; $f.Controls.Add($errorText)
    $copyError=New-Object System.Windows.Forms.Button; $copyError.Text='Copy Error Details'; $copyError.Location=New-Object System.Drawing.Point(20,620); $copyError.Size=New-Object System.Drawing.Size(160,30); $copyError.Visible=$false; $copyError.Anchor=[System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left; $f.Controls.Add($copyError)
    $copyError.Add_Click({ [System.Windows.Forms.Clipboard]::SetText($errorText.Text); $status.Text='Error details copied.'; $status.ForeColor=[System.Drawing.Color]::DarkGreen })
    $regen=New-Object System.Windows.Forms.Button; $regen.Text='Regenerate'; $regen.Location=New-Object System.Drawing.Point(250,620); $regen.Size=New-Object System.Drawing.Size(100,34); $regen.Visible=$false; $regen.Anchor=[System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Right; $f.Controls.Add($regen)
    $add=New-Object System.Windows.Forms.Button; $add.Text='Add to Anki'; $add.Location=New-Object System.Drawing.Point(350,620); $add.Size=New-Object System.Drawing.Size(110,34); $add.Visible=$false; $add.Anchor=[System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Right; $f.Controls.Add($add)
    $skip=New-Object System.Windows.Forms.Button; $skip.Text='Skip'; $skip.Location=New-Object System.Drawing.Point(180,620); $skip.Size=New-Object System.Drawing.Size(70,34); $skip.Visible=$false; $skip.Anchor=[System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Right; $f.Controls.Add($skip)
    $forceNewState=@{Value=$false}
    $gen.Add_Click({
        if(-not $gen.Enabled){return}
        if ([string]::IsNullOrWhiteSpace($word.Text)) { $f.ClientSize=New-Object System.Drawing.Size(480,145);$status.Location=New-Object System.Drawing.Point(20,120);$status.Text='Enter a word first.';$status.ForeColor=[System.Drawing.Color]::Firebrick;$status.Visible=$true;return }
        $sendState=@{Confirmed=$false}
        $f.ClientSize=New-Object System.Drawing.Size([Math]::Max(480,$f.ClientSize.Width),145)
        $status.Location=New-Object System.Drawing.Point(20,120);$status.Width=$f.ClientSize.Width-40;$status.Text='Sending word to ChatGPT…';$status.ForeColor=[System.Drawing.Color]::DimGray;$status.Visible=$true
        $errorText.Visible=$false;$copyError.Visible=$false;$add.Visible=$false;$regen.Visible=$false;$skip.Visible=$false
        $forceNew=$forceNewState.Value;$forceNewState.Value=$false
        $gen.Enabled=$false;$f.Refresh();[System.Windows.Forms.Application]::DoEvents()
        $onSent={
            param($context)
            $context.SendState.Confirmed=$true
            Expand-EntryPanel $context.Form $context.WordBox $context.GenerateButton $context.Fields $context.DetailControls $context.Status $context.ErrorText $context.CopyError $context.AddButton $context.RegenerateButton $context.SkipButton
        }
        $onSentContext=@{Form=$f;WordBox=$word;GenerateButton=$gen;Fields=$fields;DetailControls=$detailControls;Status=$status;ErrorText=$errorText;CopyError=$copyError;AddButton=$add;RegenerateButton=$regen;SkipButton=$skip;SendState=$sendState}
        try {
            $obj=Invoke-ChatGPTWord $word.Text.Trim() $status $f $onSent $onSentContext $forceNew
            $status.Text='Formatting the recognized answer for review…';$status.ForeColor=[System.Drawing.Color]::DimGray;$f.Refresh()
            $fields['JapaneseWord'].Text=[string]$obj.japanese_word; $fields['JapaneseReading'].Text=[string]$obj.japanese_reading; $fields['Word'].Text=[string]$obj.english_word; $fields['Chinese'].Text=[string]$obj.chinese_meaning; $fields['Japanese'].Text=[string]$obj.japanese_example; $fields['English'].Text=[string]$obj.english_example
            $headwordValid=Test-JapaneseHeadword $word.Text.Trim() $obj
            $regen.Visible=$true;$regen.Enabled=$true;$skip.Visible=$true;$add.Visible=$headwordValid
            $status.Location=New-Object System.Drawing.Point(20,540)
            if($headwordValid){$status.Text='Response recognized. Review the fields before adding.';$status.ForeColor=[System.Drawing.Color]::DarkGreen}else{$status.Text='Japanese headword or kana reading is missing or invalid. Click Regenerate or Skip.';$status.ForeColor=[System.Drawing.Color]::Firebrick}
            Write-Diagnostic "Review fields populated: word=$([string]$obj.english_word); japaneseHeadwordValid=$headwordValid; readingChars=$(([string]$obj.japanese_reading).Length)"
        } catch {
            $errorMessage=Get-EnglishErrorText $_.Exception.Message $_.Exception.GetType().Name
            $details="Generation failed: $errorMessage`r`nError type: $($_.Exception.GetType().FullName)`r`nLocation: $($_.ScriptStackTrace)`r`n`r`nMost recent captured text:`r`n$script:LastChatText"
            Write-Diagnostic $details
            $errorText.Text=$details; $errorText.Visible=$true; $copyError.Visible=$true
            if($sendState.Confirmed){
                $f.ClientSize=New-Object System.Drawing.Size([Math]::Max(480,$f.ClientSize.Width),670)
                $regen.Visible=$true;$regen.Enabled=$true
                $errorText.Location=New-Object System.Drawing.Point(20,565);$errorText.Width=$f.ClientSize.Width-40
                $copyError.Location=New-Object System.Drawing.Point(20,620)
                foreach($control in $detailControls){$control.Visible=$false}
                $status.Location=New-Object System.Drawing.Point(20,540)
                $status.Text='Review panel failed to open. Copy Error Details for troubleshooting.'
            }else{
                $f.ClientSize=New-Object System.Drawing.Size([Math]::Max(480,$f.ClientSize.Width),240)
                $errorText.Location=New-Object System.Drawing.Point(20,150);$errorText.Width=$f.ClientSize.Width-40
                $copyError.Location=New-Object System.Drawing.Point(20,205)
                foreach($control in $detailControls){$control.Visible=$false}
                $status.Location=New-Object System.Drawing.Point(20,120)
                $status.Text='Send failed. Copy the diagnostic details below.'
            }
            $status.ForeColor=[System.Drawing.Color]::Firebrick
        }
        finally {
            $gen.Enabled=(-not $sendState.Confirmed)
            $f.TopMost=$true; $f.WindowState='Normal'; [void]$f.Activate(); $f.BringToFront(); [System.Windows.Forms.Application]::DoEvents()
        }
    })
    $regen.Add_Click({
        if(-not $regen.Enabled -or [string]::IsNullOrWhiteSpace($word.Text)){return}
        $regen.Enabled=$false;$forceNewState.Value=$true;$gen.Enabled=$true
        try { [void]$gen.PerformClick() }
        finally { $forceNewState.Value=$false;$regen.Enabled=$true }
    })
    $add.Add_Click({
        if ([string]::IsNullOrWhiteSpace($fields['Word'].Text) -or [string]::IsNullOrWhiteSpace($fields['Chinese'].Text) -or [string]::IsNullOrWhiteSpace($fields['Japanese'].Text) -or [string]::IsNullOrWhiteSpace($fields['English'].Text)) { $status.Text='Review all four generated fields first.'; $status.ForeColor=[System.Drawing.Color]::Firebrick; return }
        if(-not (Test-JapaneseHeadword $word.Text.Trim() ([pscustomobject]@{japanese_word=$fields['JapaneseWord'].Text;japanese_reading=$fields['JapaneseReading'].Text}))){$status.Text='Japanese headword or kana reading is missing or invalid. Regenerate the answer before adding.';$status.ForeColor=[System.Drawing.Color]::Firebrick;$regen.Visible=$true;$skip.Visible=$true;return}
        $add.Enabled=$false; $status.Text='Connecting to Anki…'; $status.ForeColor=[System.Drawing.Color]::DimGray; $f.Refresh()
        try { Write-Diagnostic "Anki import started: word=$($fields['Word'].Text.Trim()); deck=$($script:Config.Deck)"; Add-VocabularyNote $fields['Word'].Text.Trim() $fields['Chinese'].Text $fields['Japanese'].Text $fields['English'].Text '' $fields['JapaneseWord'].Text $fields['JapaneseReading'].Text; Write-Diagnostic "Anki import completed: word=$($fields['Word'].Text.Trim())"; Reset-EntryPanel $f $word $gen $fields $detailControls $status $errorText $copyError $add $regen $skip; $notify.ShowBalloonTip(2500,'Anki Vocab Tray','Card added. Enter another word.',[System.Windows.Forms.ToolTipIcon]::Info) }
        catch {
            $errorMessage=Get-EnglishErrorText $_.Exception.Message $_.Exception.GetType().Name
            $details="Anki import failed: $errorMessage"
            Write-Diagnostic $details
            $errorText.Text=$details; $errorText.Visible=$true; $copyError.Visible=$true
            if($errorMessage.StartsWith('Duplicate entry:')){$status.Text=$errorMessage}else{$status.Text='Import failed. Click Copy Error Details to copy the error.'}; $status.ForeColor=[System.Drawing.Color]::Firebrick
        }
        finally { $add.Enabled=$true }
    })
    $skip.Add_Click({
        if(-not $skip.Enabled){return}
        Write-Diagnostic "Vocabulary entry skipped: input=$($word.Text.Trim())"
        Reset-EntryPanel $f $word $gen $fields $detailControls $status $errorText $copyError $add $regen $skip
        $notify.ShowBalloonTip(1800,'Entry skipped','Enter another word.',[System.Windows.Forms.ToolTipIcon]::Info)
    })
    [void]$f.ShowDialog()
}

$notify=New-Object System.Windows.Forms.NotifyIcon
if(Test-Path -LiteralPath $script:IconPath){$script:AppIcon=[System.Drawing.Icon]::new($script:IconPath);$notify.Icon=$script:AppIcon}else{$notify.Icon=[System.Drawing.SystemIcons]::Application}
$notify.Text="Anki Vocab Tray $script:AppVersion"; $notify.Visible=$true
$menu=New-Object System.Windows.Forms.ContextMenuStrip
$addItem=$menu.Items.Add('Add Word'); $addItem.Add_Click({ Show-Entry })
$openChatItem=$menu.Items.Add('Open ChatGPT'); $openChatItem.Add_Click({ Open-ChatGPT })
$initItem=$menu.Items.Add('Copy Setup Prompt'); $initItem.Add_Click({ Copy-InitPrompt })
$settingsItem=$menu.Items.Add('Settings'); $settingsItem.Add_Click({ Show-Settings })
$shortcutItem=$menu.Items.Add('Create Desktop Shortcut'); $shortcutItem.Add_Click({ try { Create-DesktopShortcut } catch { $notify.ShowBalloonTip(5000,'Shortcut creation failed',(Get-EnglishErrorText $_.Exception.Message $_.Exception.GetType().Name),[System.Windows.Forms.ToolTipIcon]::Error) } })
[void]$menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
$quitItem=$menu.Items.Add('Exit'); $quitItem.Add_Click({ $notify.Visible=$false; [System.Windows.Forms.Application]::Exit() })
$notify.ContextMenuStrip=$menu
$notify.Add_DoubleClick({ Show-Entry })
$notify.ShowBalloonTip(3500,"Anki Vocab Tray $script:AppVersion",'Running in the system tray. Startup diagnostics were written.', [System.Windows.Forms.ToolTipIcon]::Info)
[System.Windows.Forms.Application]::Run()
