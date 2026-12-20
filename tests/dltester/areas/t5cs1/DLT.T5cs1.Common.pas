unit DLT.T5cs1.Common;

/// <summary>Shared helpers of the t5cs1 twins (DTEST5C slice 1, 1.69): source-text reads of the repo, case-sensitive regex matches (the runners' [regex]::Match), the plugin comment stripper of run_draglintexe_guarded, and an engine run whose stdout lands in a file as raw bytes (the preprocess runners compare bytes).</summary>
/// <remarks>Scratch folders come from TC4Fx (DLT.T2c4.Common); the helpers here own nothing. Every engine call is a SPAWNED engine (TT3.Go / TDLProcess).</remarks>

interface

uses
  System.SysUtils,
  System.Classes,
  System.RegularExpressions,
  System.JSON,
  System.Generics.Collections,
  DLT.T2c4.Common;

const
  /// <summary>Space byte.</summary>
  BYTE_SPACE = 32;
  /// <summary>LF byte.</summary>
  BYTE_LF = 10;
  /// <summary>Hard limit in ms of one spawned child.</summary>
  PROC_TIMEOUT_MS = 120000;

type
  /// <summary>Static helpers of the t5cs1 twins.</summary>
  TT5 = class
  public
    /// <summary>Reads a repo file as text (the runners' Get-Content -Raw / ReadAllText).</summary>
    /// <param name="pRel">Repo-relative path.</param>
    /// <returns>The file text.</returns>
    class function Src(const pRel: string): string;
    /// <summary>Case-sensitive regex match, like the runners' [regex]::Match.</summary>
    /// <param name="pText">Subject.</param>
    /// <param name="pPattern">Pattern.</param>
    /// <returns>The match (check Success).</returns>
    class function Cs(const pText, pPattern: string): TMatch;
    /// <summary>Every product version literal of DragLint.Plugin.UsagesForm.pas ('v1.70.0-alpha ...', 'v2.0.0 ...').</summary>
    /// <param name="pText">The unit's text.</param>
    /// <returns>The versions with their 'v', in file order; a pre-release suffix is kept and is optional.</returns>
    class function UsagesFormVersions(const pText: string): TArray<string>;
    /// <summary>Like Cs with the Singleline option (dot matches LF), the runners' [regex]::Match(..., 'Singleline').</summary>
    /// <param name="pText">Subject.</param>
    /// <param name="pPattern">Pattern.</param>
    /// <returns>The match (check Success).</returns>
    class function CsS(const pText, pPattern: string): TMatch;
    /// <summary>Text of a named group; '' when the match failed.</summary>
    class function Grp(const pM: TMatch; const pName: string): string;
    /// <summary>Text of a numbered group; '' when the match failed.</summary>
    class function GrpI(const pM: TMatch; pIdx: Integer): string;
    /// <summary>Parses JSON text; the value is owned by pKeep. Nil when the text is not JSON.</summary>
    class function Parse(const pText: string; pKeep: TObjectList<TJSONValue>): TJSONValue;
    /// <summary>String value (TJSONValue.Value) of a key or dotted path; '' when absent.</summary>
    class function JStr(pObj: TJSONValue; const pPath: string): string;
    /// <summary>Number of elements of a JSON array whose pKey equals pVal (case-insensitive, PowerShell -eq).</summary>
    class function CountWhere(pArr: TJSONArray; const pKey, pVal: string): Integer;
    /// <summary>Number of case-sensitive matches ([regex]::Matches(...).Count).</summary>
    class function CsCount(const pText, pPattern: string): Integer;
    /// <summary>Replaces every case-insensitive match (PowerShell -replace).</summary>
    class function Repl(const pText, pPattern, pWith: string): string;
    /// <summary>The comment/string stripper of run_draglintexe_guarded.ps1 (PasStrip.Code): strings, // comments, braces and (* *) become blanks.</summary>
    class function StripPas(const pText: string): string;
    /// <summary>Runs the engine with stdout redirected to a file through cmd.exe /c, returns the raw bytes. Every path of the call must be free of spaces.</summary>
    /// <param name="pFx">Scratch folder owner.</param>
    /// <param name="pArgs">Engine arguments.</param>
    /// <param name="pOutName">File name (inside the scratch folder) that receives stdout.</param>
    /// <param name="pExit">Exit code of the engine (cmd.exe /c returns it).</param>
    /// <returns>The bytes the engine wrote to stdout.</returns>
    class function RunBytes(pFx: TC4Fx; const pArgs: array of string; const pOutName: string; out pExit: Integer): TBytes;
    /// <summary>Byte-for-byte equality.</summary>
    class function BytesEqual(const pA, pB: TBytes): Boolean;
    /// <summary>Bytes as ASCII text (every byte kept as one char).</summary>
    class function AsciiOf(const pB: TBytes): string;
    /// <summary>True when every byte of [pStart, pEnd) is a space or LF (False when the range is past the end of the bytes).</summary>
    class function IsBlanked(const pB: TBytes; pStart, pEnd: Integer): Boolean;
    /// <summary>Lower-case hex MD5 of the bytes.</summary>
    class function Md5Hex(const pB: TBytes): string;
    /// <summary>Splits text at LF, dropping a trailing CR of each line.</summary>
    class function Lines(const pText: string): TArray<string>;
    /// <summary>Counts the lines whose file name part equals pLeaf (case-insensitive), as run_closure_preprocess's Get-LeafCount.</summary>
    class function LeafCount(const pLines: TArray<string>; const pLeaf: string): Integer;
    /// <summary>Writes ASCII text with CRLF line ends to a file.</summary>
    class procedure PutAscii(const pPath: string; const pLines: array of string);
  end;

implementation

uses
  System.IOUtils,
  System.Hash,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

class function TT5.Src(const pRel: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo(pRel));
end;

class function TT5.UsagesFormVersions(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var M: TMatch in TRegEx.Matches(pText, '''(v\d+\.\d+\.\d+(?:-\w+)?)[ '']') do
    Result:= Result + [M.Groups[1].Value];
end;

class function TT5.Cs(const pText, pPattern: string): TMatch;
begin
  Result:= TRegEx.Match(pText, pPattern);
end;

class function TT5.CsS(const pText, pPattern: string): TMatch;
begin
  Result:= TRegEx.Match(pText, pPattern, [roSingleLine]);
end;

class function TT5.Grp(const pM: TMatch; const pName: string): string;
begin
  Result:= (if pM.Success then pM.Groups[pName].Value else '');
end;

class function TT5.GrpI(const pM: TMatch; pIdx: Integer): string;
begin
  Result:= (if pM.Success then pM.Groups[pIdx].Value else '');
end;
class function TT5.Parse(const pText: string; pKeep: TObjectList<TJSONValue>): TJSONValue;
begin
  Result:= TJSONObject.ParseJSONValue(pText);
  if Result <> nil then
    pKeep.Add(Result);
end;

class function TT5.JStr(pObj: TJSONValue; const pPath: string): string;
begin
  var V: TJSONValue:= (if pObj = nil then nil else pObj.FindValue(pPath));
  Result:= (if V = nil then '' else V.Value);
end;

class function TT5.CountWhere(pArr: TJSONArray; const pKey, pVal: string): Integer;
begin
  Result:= 0;
  for var E: TJSONValue in pArr do
    if SameText(JStr(E, pKey), pVal) then
      Inc(Result);
end;
class function TT5.CsCount(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pPattern).Count;
end;

class function TT5.Repl(const pText, pPattern, pWith: string): string;
begin
  Result:= TRegEx.Replace(pText, pPattern, pWith, [roIgnoreCase]);
end;

class function TT5.StripPas(const pText: string): string;
begin
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    var I: Integer:= 1;
    var N: Integer:= Length(pText);
    while I <= N do
    begin
      var C: Char:= pText[I];
      if C = '''' then
      begin
        Inc(I);
        while I <= N do
        begin
          if pText[I] = '''' then
          begin
            if (I + 1 <= N) and (pText[I + 1] = '''') then
            begin
              Inc(I, 2);
              Continue;
            end;
            Break;
          end;
          if pText[I] = #10 then
            Break;
          Inc(I);
        end;
        Inc(I);
        Sb.Append(' ');
      end
      else if (C = '/') and (I + 1 <= N) and (pText[I + 1] = '/') then
      begin
        while (I <= N) and (pText[I] <> #10) do
          Inc(I);
      end
      else if C = '{' then
      begin
        Inc(I);
        while (I <= N) and (pText[I] <> '}') do
          Inc(I);
        Inc(I);
        Sb.Append(' ');
      end
      else if (C = '(') and (I + 1 <= N) and (pText[I + 1] = '*') then
      begin
        Inc(I, 2);
        while (I + 1 <= N) and not ((pText[I] = '*') and (pText[I + 1] = ')')) do
          Inc(I);
        Inc(I, 2);
        Sb.Append(' ');
      end
      else
      begin
        Sb.Append(C);
        Inc(I);
      end;
    end;
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

class function TT5.RunBytes(pFx: TC4Fx; const pArgs: array of string; const pOutName: string; out pExit: Integer): TBytes;
begin
  var OutFile: string:= pFx.P(pOutName);
  var A: TArray<string>:= ['/c', TT3.Exe];
  for var S: string in pArgs do
    A:= A + [S];
  A:= A + ['>', OutFile, '2>NUL'];
  var R: TDLProcResult:= TDLProcess.Run('cmd.exe', A, pFx.Work, PROC_TIMEOUT_MS);
  pExit:= R.ExitCode;
  Result:= TFile.ReadAllBytes(OutFile);
end;

class function TT5.BytesEqual(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and CompareMem(pA, pB, Length(pA));
end;

class function TT5.AsciiOf(const pB: TBytes): string;
begin
  Result:= TEncoding.ASCII.GetString(pB);
end;

class function TT5.IsBlanked(const pB: TBytes; pStart, pEnd: Integer): Boolean;
begin
  Result:= pEnd <= Length(pB);
  if Result then
    for var K: Integer:= pStart to pEnd - 1 do
      if (pB[K] <> BYTE_SPACE) and (pB[K] <> BYTE_LF) then
        Exit(False);
end;

class function TT5.Md5Hex(const pB: TBytes): string;
begin
  var H: THashMD5:= THashMD5.Create;
  H.Update(pB);
  Result:= LowerCase(H.HashAsString);
end;

class function TT5.Lines(const pText: string): TArray<string>;
begin
  Result:= pText.Split([#10]);
  for var I: Integer:= 0 to High(Result) do
    Result[I]:= Result[I].TrimRight([#13]);
end;

class function TT5.LeafCount(const pLines: TArray<string>; const pLeaf: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
  begin
    var T: string:= L.Trim;
    if (T <> '') and SameText(ExtractFileName(T), pLeaf) then
      Inc(Result);
  end;
end;

class procedure TT5.PutAscii(const pPath: string; const pLines: array of string);
begin
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    for var L: string in pLines do
      Sb.Append(L).Append(#13#10);
    TFile.WriteAllText(pPath, Sb.ToString, TEncoding.ASCII);
  finally
    Sb.Free;
  end;
end;

end.
