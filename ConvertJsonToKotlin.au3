#include <GUIConstantsEx.au3>
#include <WindowsConstants.au3>
#include <EditConstants.au3>
#include <StringConstants.au3>

; Create Form with Two Edit Boxes
Local $hGUI = GUICreate("Live JSON to Kotlin Converter", 820, 500, -1, -1, BitOR($WS_CAPTION, $WS_SYSMENU, $WS_MINIMIZEBOX))

GUICtrlCreateLabel("Class Name:", 16, 16, 75, 20)
Local $idClassName = GUICtrlCreateInput("newclass", 92, 13, 180, 24)

; First Edit Box (JSON Input)
GUICtrlCreateLabel("JSON Input (paste here):", 16, 46, 220, 20)
Local $idJsonEdit = GUICtrlCreateEdit( _
    '{' & @CRLF & _
    '  "username": "string",' & @CRLF & _
    '  "password": "string",' & @CRLF & _
    '  "id": 0' & @CRLF & _
    '}', _
    16, 68, 385, 410, BitOR($ES_MULTILINE, $ES_AUTOVSCROLL, $ES_AUTOHSCROLL, $WS_VSCROLL, $WS_HSCROLL, $ES_WANTRETURN))
GUICtrlSetFont($idJsonEdit, 10, 400, 0, "Consolas")

; Second Edit Box (Kotlin Output)
GUICtrlCreateLabel("Kotlin Output:", 419, 46, 220, 20)
Local $idKotlinEdit = GUICtrlCreateEdit("", 419, 68, 385, 410, BitOR($ES_MULTILINE, $ES_AUTOVSCROLL, $ES_AUTOHSCROLL, $WS_VSCROLL, $WS_HSCROLL, $ES_READONLY))
GUICtrlSetFont($idKotlinEdit, 10, 400, 0, "Consolas")

Local $sLastJson = ""
Local $sLastClass = ""

; Convert initial sample on startup
ConvertLive()
GUISetState(@SW_SHOW, $hGUI)

While 1
    Switch GUIGetMsg()
        Case $GUI_EVENT_CLOSE
            ExitLoop
    EndSwitch

    Local $sCurJson = GUICtrlRead($idJsonEdit)
    Local $sCurClass = GUICtrlRead($idClassName)
    If $sCurJson <> $sLastJson Or $sCurClass <> $sLastClass Then
        $sLastJson = $sCurJson
        $sLastClass = $sCurClass
        ConvertLive()
    EndIf
WEnd

GUIDelete($hGUI)

Func ConvertLive()
    Local $sClassName = SanitizeIdentifier(StringStripWS(GUICtrlRead($idClassName), $STR_STRIPLEADING + $STR_STRIPTRAILING))
    If $sClassName = "" Then $sClassName = "newclass"

    Local $sJson = GUICtrlRead($idJsonEdit)
    GUICtrlSetData($idKotlinEdit, BuildKotlinClass($sJson, $sClassName))
EndFunc

Func BuildKotlinClass($sJson, $sClassName)
    Local $aObj = StringRegExp($sJson, "(?s)\{(.*)\}", 1)
    If @error Or UBound($aObj) < 1 Then
        Return "// Paste a valid JSON object { ... } in the left box."
    EndIf

    Local $aMatches = StringRegExp($aObj[0], '(?s)"((?:\\.|[^"\\])*)"\s*:\s*("(?:\\.|[^"\\])*"|true|false|null|-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?|\[(?:[^\[\]]|(?R))*\]|\{(?:[^{}]|(?R))*\})', 4)
    If @error Then
        Return "// No key/value pairs detected yet."
    EndIf

    Local $sOut = "@Serializable" & @CRLF
    $sOut &= "data class " & $sClassName & "(" & @CRLF

    Local $iCount = UBound($aMatches)
    For $i = 0 To $iCount - 1
        Local $aPair = $aMatches[$i]
        Local $sKey = SanitizeIdentifier(UnescapeJsonString($aPair[1]))
        Local $sRawVal = StringStripWS($aPair[2], $STR_STRIPLEADING + $STR_STRIPTRAILING)
        Local $sType = InferKotlinType($sRawVal)

        Local $sComma = ($i < $iCount - 1) ? "," : ""
        $sOut &= "    val " & $sKey & ": " & $sType & $sComma & @CRLF
    Next

    $sOut &= ")"
    Return $sOut
EndFunc

Func InferKotlinType($sVal)
    If StringLeft($sVal, 1) = '"' Then
        Return "String"
    ElseIf $sVal = "true" Or $sVal = "false" Then
        Return "Boolean"
    ElseIf $sVal = "null" Then
        Return "String?"
    ElseIf StringLeft($sVal, 1) = "[" Then
        Local $sInner = StringStripWS(StringMid($sVal, 2, StringLen($sVal) - 2), $STR_STRIPLEADING + $STR_STRIPTRAILING)
        If $sInner = "" Then Return "List<Any>"
        Return "List<" & InferKotlinType($sInner) & ">"
    ElseIf StringLeft($sVal, 1) = "{" Then
        Return "Map<String, Any>"
    ElseIf StringRegExp($sVal, "^-?\d+$") Then
        Local $nInt = Number($sVal, 1)
        If $nInt >= -2147483648 And $nInt <= 2147483647 Then
            Return "Int"
        Else
            Return "Long"
        EndIf
    ElseIf StringRegExp($sVal, "^-?\d+\.\d+([eE][+-]?\d+)?$") Then
        Return "Double"
    EndIf
    Return "String"
EndFunc

Func UnescapeJsonString($sStr)
    $sStr = StringReplace($sStr, '\"', '"')
    $sStr = StringReplace($sStr, '\\', '\')
    Return $sStr
EndFunc

Func SanitizeIdentifier($sName)
    $sName = StringRegExpReplace($sName, "[^A-Za-z0-9_]", "_")
    If StringRegExp($sName, "^[0-9]") Then $sName = "_" & $sName
    If $sName = "" Then $sName = "field"
    Return $sName
EndFunc