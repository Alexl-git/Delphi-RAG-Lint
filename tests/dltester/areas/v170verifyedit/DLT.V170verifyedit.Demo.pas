unit DLT.V170verifyedit.Demo;

/// <summary>The private project of areas v170verifyedit and v170verifywrite, and readers for the answers.</summary>
/// <remarks>Demo.dpr and DemoUser use DemoBase; DemoFar uses only DemoUser but calls a method of a DemoBase class (an
/// indirect dependant, which only the index knows). The settings file is the one RAD Studio would write.</remarks>

interface

uses
  System.JSON,
  DLT.T2c4.Common;

const
  /// <summary>Line break of the sources below.</summary>
  LF = #10;
  /// <summary>The settings file of the project.</summary>
  CFG = 'Demo.delphilsp.json';
  /// <summary>The unit the tests edit.</summary>
  UNIT_BASE = 'DemoBase.pas';
  /// <summary>The unit that uses it.</summary>
  UNIT_USER = 'DemoUser.pas';
  /// <summary>Index of the project.</summary>
  DEMO_DB = '_D-RAG\Demo.sqlite';
  /// <summary>Text of DemoBase.</summary>
  SRC_BASE = 'unit DemoBase;' + LF + 'interface' + LF + 'type' + LF + '  TBase = class' + LF + '    function Val(X: Integer): Integer;' + LF +
    '  end;' + LF + 'function Twice(X: Integer): Integer;' + LF + 'implementation' + LF + 'function TBase.Val(X: Integer): Integer;' + LF + 'begin' + LF +
    '  Result:= X;' + LF + 'end;' + LF + 'function Twice(X: Integer): Integer;' + LF + 'begin' + LF + '  Result:= X * 2;' + LF + 'end;' + LF + 'end.' + LF;

/// <summary>Writes and indexes the project.</summary>
/// <param name="pTag">Name part of the work folder.</param>
/// <returns>The fixture; the caller frees it, which deletes the folder.</returns>
function NewDemo(const pTag: string): TC4Fx;
/// <summary>Indexes the project again.</summary>
/// <param name="pFx">The fixture.</param>
procedure IndexDemo(pFx: TC4Fx);
/// <summary>Adds DemoOdd to the project and the index: it does not use DemoBase and calls Val of a Variant, a call nobody can
/// resolve.</summary>
/// <param name="pFx">The fixture.</param>
procedure AddUnresolvedCaller(pFx: TC4Fx);
/// <summary>The string at a path of an answer.</summary>
/// <param name="pJ">The answer or a part of it; nil is allowed.</param>
/// <param name="pPath">The path.</param>
/// <returns>'' when absent.</returns>
function Str(pJ: TJSONValue; const pPath: string): string;
/// <summary>The errors of an answer.</summary>
/// <param name="pJ">The answer.</param>
/// <returns>'file(line) code;' of each, in the order reported.</returns>
function Errors(pJ: TJSONValue): string;
/// <summary>The file names of an array of paths, or of objects with a file.</summary>
/// <param name="pJ">The answer.</param>
/// <param name="pKey">The array's path.</param>
/// <returns>The names, each followed by a blank.</returns>
function Names(pJ: TJSONValue; const pKey: string): string;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DUnitX.TestFramework,
  DLT.T4f.Common;

const
  STUDIO = 'C:\Program Files (x86)\Embarcadero\Studio\37.0';  // dl:ok hardcoded-absolute-path@ad8c -- REVIEWED 2026-12-16 LSPV4: the default Studio 37.0 folder, as in area v170proxyset
  SRC_USER = 'unit DemoUser;' + LF + 'interface' + LF + 'uses' + LF + '  DemoBase;' + LF + 'type' + LF + '  THolder = class' + LF + '    Item: TBase;' + LF +
    '  end;' + LF + 'function UseIt: Integer;' + LF + 'implementation' + LF + 'function UseIt: Integer;' + LF + 'begin' + LF + '  Result:= Twice(3);' + LF +
    'end;' + LF + 'end.' + LF;
  SRC_FAR = 'unit DemoFar; { not a user of DemoBase }' + LF + 'interface' + LF + 'uses' + LF + '  DemoUser;' + LF + 'function Far: Integer;' + LF + 'implementation' + LF +
    'function Far: Integer;' + LF + 'var' + LF + '  H: THolder;' + LF + 'begin' + LF + '  H:= THolder.Create;' + LF + '  Result:= H.Item.Val(1);' + LF +
    'end;' + LF + 'end.' + LF;
  SRC_DPR = 'program Demo;' + LF + 'uses' + LF + '  DemoBase in ''DemoBase.pas'',' + LF + '  DemoUser in ''DemoUser.pas'',' + LF +
    '  DemoFar in ''DemoFar.pas'';' + LF + 'begin' + LF + '  Writeln(Twice(2) + UseIt + Far);' + LF + 'end.' + LF;
  SRC_ODD = 'unit DemoOdd;' + LF + 'interface' + LF + 'procedure Odd(const X: Variant);' + LF + 'implementation' + LF + 'procedure Odd(const X: Variant);' + LF +
    'begin' + LF + '  X.Val(1);' + LF + 'end;' + LF + 'end.' + LF;

function Str(pJ: TJSONValue; const pPath: string): string;
begin
  Result:= '';
  if pJ <> nil then pJ.TryGetValue<string>(pPath, Result);
end;

function Errors(pJ: TJSONValue): string;
begin
  Result:= '';
  var A: TJSONArray:= nil;
  if (pJ <> nil) and pJ.TryGetValue<TJSONArray>('errors', A) then
    for var E in A do Result:= Result + Format('%s(%s) %s;', [ExtractFileName(Str(E, 'file')), Str(E, 'line'), Str(E, 'code')]);
end;

function Names(pJ: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  var A: TJSONArray:= nil;
  if (pJ <> nil) and pJ.TryGetValue<TJSONArray>(pKey, A) then
    for var E in A do Result:= Result + ExtractFileName(if E is TJSONObject then Str(E, 'file') else E.Value) + ' ';
end;


procedure IndexDemo(pFx: TC4Fx);
begin
  var R: TC4Res:= pFx.Run(['index', '--project', pFx.P('Demo.dpr'), '--db', pFx.P(DEMO_DB), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'fixture index; ' + R.Out);
end;

procedure AddUnresolvedCaller(pFx: TC4Fx);
begin
  pFx.Put('DemoOdd.pas', SRC_ODD);
  pFx.Put('Demo.dpr', SRC_DPR.Replace('DemoFar in ''DemoFar.pas''', 'DemoFar in ''DemoFar.pas'',' + LF + '  DemoOdd in ''DemoOdd.pas'''));
  IndexDemo(pFx);
end;

function NewDemo(const pTag: string): TC4Fx;
begin
  Result:= TC4Fx.Create(pTag);
  Result.OutOnly:= True;
  Result.Put(UNIT_BASE, SRC_BASE);
  Result.Put('DemoUser.pas', SRC_USER);
  Result.Put('DemoFar.pas', SRC_FAR);
  Result.Put('Demo.dpr', SRC_DPR);
  Result.Put('Demo.dproj', '<Project/>' + LF);
  var Units: string:= '';
  for var N in ['DemoBase', 'DemoUser', 'DemoFar'] do
    Units:= Units + (if Units = '' then '' else ',') + '{"name":"' + N + '","file":' + TT4fRpc.JStr(TT4fRpc.FileUri(Result.P(N + '.pas'))) + '}';
  var Lib: string:= '"' + STUDIO + '\lib\win64\release"';
  Result.Put(CFG, '{"settings":{"project":' + TT4fRpc.JStr(TT4fRpc.FileUri(Result.P('Demo.dpr'))) + ',"dllname":"dcc64370.dll","dccOptions":' +
    TT4fRpc.JStr('--no-config -NSWinapi;System.Win;Data;System;Vcl -U' + Lib + ' -I' + Lib + ' -CC') + ',"projectFiles":[' + Units +
    '],"includeDCUsInUsesCompletion":true,"enableKeyWordCompletion":true,"browsingPaths":[]}}');
  TDirectory.CreateDirectory(Result.P('_D-RAG'));
  IndexDemo(Result);
end;

end.
