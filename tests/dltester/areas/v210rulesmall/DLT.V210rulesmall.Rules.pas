unit DLT.V210rulesmall.Rules;

/// <summary>Tests of the last 2.1 research rules: one fixture per rule with hit lines and silent lines.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210rulesmall')]
  TDLV210RuleSmallTest = class
  public
    /// <summary>dangling-else: an else under the outer if is reported, also through a loop; an else under its own if, a
    /// bracketed inner if, one-line ifs and an else-if chain are silent.</summary>
    [Test] procedure DanglingElse;
    /// <summary>write-to-read-only-open: writes after fmOpenRead and OpenKeyReadOnly are reported; another mode, a second
    /// assignment, a reading call and a second writable open are silent.</summary>
    [Test] procedure WriteToReadOnlyOpen;
    /// <summary>thread-com-without-coinitialize: COM, ADO and XML in Execute and in an anonymous thread are reported; a
    /// synchronized method, another method and a class that is no thread are silent.</summary>
    [Test] procedure ThreadCom;
    /// <summary>thread-com-without-coinitialize: a unit that calls CoInitialize is silent, an index proves a thread whose
    /// parent is declared in another unit.</summary>
    [Test] procedure ThreadComIndexed;
    /// <summary>except-only-reraises: an except part of bare raises is reported; a raise beside a working handler, a logged
    /// and a new exception are silent.</summary>
    [Test] procedure ExceptOnlyReraises;
    /// <summary>doc-deprecated-without-directive: a comment that opens with the word or the tag is reported; the directive,
    /// a mention in a sentence, a comment further up and an implementation are silent.</summary>
    [Test] procedure DocDeprecated;
    /// <summary>repeated-word: a doubled small word in a comment or a literal is reported, on its own line; words that may
    /// stand twice, hyphens and code are silent.</summary>
    [Test] procedure RepeatedWord;
  end;

implementation

uses
  DLT.V210ruletext.Common;

const
  HIT = '// HIT';

// positive-control: dangling-else
procedure TDLV210RuleSmallTest.DanglingElse;
begin
  TRuleTextFixture.Check('dangling-else', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(A, B, C: Boolean);',
    'var',
    '  I: Integer;',
    'begin',
    '  if A then',
    '    if B then',
    '      X',
    '  else  // HIT',
    '    Y;',
    '  if A then',
    '    for I:= 1 to 2 do',
    '      if B then',
    '        X',
    '  else  // HIT',
    '    Y;',
    '  if A then',
    '    if B then',
    '      X',
    '    else',
    '      Y;',
    '  if A then',
    '  begin',
    '    if B then',
    '      X;',
    '  end',
    '  else',
    '    Y;',
    '  if A then if B then',
    '    X',
    '  else',
    '    Y;',
    '  if A then',
    '    X',
    '  else if B then',
    '    Y',
    '  else',
    '    Z;',
    '  if A then',
    '    if B then',
    '      X',
    '{$IFDEF LOGGING}',
    '    ; Log',
    '{$ENDIF}',
    '  else',
    '    Z;',
    '  if A then',
    '    if B then X else Y;',
    'end;',
    'end.']);
end;

// positive-control: write-to-read-only-open
procedure TDLV210RuleSmallTest.WriteToReadOnlyOpen;
begin
  TRuleTextFixture.Check('write-to-read-only-open', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P(const F: string; B: TBytes; M: Word; Src: TStream);',
    'var',
    '  T: TFileStream;',
    'begin',
    '  var S:= TFileStream.Create(F, fmOpenRead or fmShareDenyNone);',
    '  S.ReadBuffer(B, 4);',
    '  S.WriteBuffer(B, 4);  // HIT',
    '  S.CopyFrom(Src, 0);  // HIT',
    '  S.Size:= 0;  // HIT',
    '  Src.CopyFrom(S, 0);',
    '  T:= TFileStream.Create(F, fmOpenRead);',
    '  T.Write(B, 4);',
    '  T:= TFileStream.Create(F, fmCreate);',
    '  T.Write(B, 4);',
    '  var U:= TFileStream.Create(F, fmOpenReadWrite);',
    '  U.Write(B, 4);',
    '  var V:= TFileStream.Create(F, fmOpenRead or M);',
    '  V.Write(B, 4);',
    'end;',
    'procedure R1;',
    'var',
    '  R: TRegistry;',
    'begin',
    '  R:= TRegistry.Create;',
    '  if R.OpenKeyReadOnly(''\Software\X'') then',
    '    R.WriteString(''a'', ''b'');  // HIT',
    '  R.Free;',
    'end;',
    'procedure R2;',
    'begin',
    '  var R:= TRegistry.Create(KEY_READ);',
    '  R.OpenKey(''\Software\X'', False);',
    '  R.ReadString(''a'');',
    '  R.DeleteValue(''a'');  // HIT',
    'end;',
    'procedure R3(A: Boolean);',
    'begin',
    '  var R:= TRegistry.Create;',
    '  if A then R.OpenKeyReadOnly(''\X'') else R.OpenKey(''\X'', True);',
    '  R.WriteString(''a'', ''b'');',
    'end;',
    'procedure R4;',
    'begin',
    '  var R:= TRegistry.Create;',
    '  R.OpenKeyReadOnly(''\X'');',
    '  Reopen(R);',
    '  R.WriteString(''a'', ''b'');',
    'end;',
    'end.']);
end;

// positive-control: thread-com-without-coinitialize
procedure TDLV210RuleSmallTest.ThreadCom;
begin
  TRuleTextFixture.Check('thread-com-without-coinitialize', HIT, [
    'unit uFx;',
    'interface',
    'type',
    '  TW = class(TThread)',
    '    procedure Execute; override;',
    '    procedure Show;',
    '  end;',
    '  TJob = class(TObject)',
    '    procedure Execute;',
    '  end;',
    'implementation',
    'procedure TW.Execute;',
    'begin',
    '  V:= CreateOleObject(''Excel.Application'');  // HIT',
    '  Q:= TADOQuery.Create(nil);  // HIT',
    '  D:= LoadXMLDocument(''a.xml'');  // HIT',
    '  L:= TStringList.Create(True);',
    '  Synchronize(procedure begin V:= CreateOleObject(''Excel.Application''); end);',
    'end;',
    'procedure TW.Show;',
    'begin',
    '  V:= CreateOleObject(''Excel.Application'');',
    'end;',
    'procedure TJob.Execute;',
    'begin',
    '  V:= CreateOleObject(''Excel.Application'');',
    'end;',
    'procedure P;',
    'begin',
    '  TThread.CreateAnonymousThread(',
    '    procedure',
    '    begin',
    '      CreateComObject(CLASS_X);  // HIT',
    '    end).Start;',
    'end;',
    'end.']);
end;

// positive-control: thread-com-without-coinitialize
procedure TDLV210RuleSmallTest.ThreadComIndexed;
begin
  TRuleTextFixture.Check('thread-com-without-coinitialize', HIT, [
    'unit uFx;',
    'interface',
    'uses uOther;',
    'type',
    '  TW = class(TBaseWorker)',
    '    procedure Execute; override;',
    '  end;',
    '  TI = class(TBaseWorker)',
    '    procedure Execute; override;',
    '  end;',
    'implementation',
    'procedure TW.Execute;',
    'begin',
    '  CreateOleObject(''Excel.Application'');  // HIT',
    'end;',
    'procedure TI.Execute;',
    'begin',
    '  inherited Execute;',
    '  CreateOleObject(''Excel.Application'');',
    'end;',
    'end.'], [
    'unit uOther;',
    'interface',
    'uses System.Classes;',
    'type',
    '  TBaseWorker = class(TThread)',
    '  end;',
    'implementation',
    'end.']);
  TRuleTextFixture.CheckSilent('thread-com-without-coinitialize', [
    'unit uFx;',
    'interface',
    'type',
    '  TW = class(TThread)',
    '    procedure Execute; override;',
    '  end;',
    'implementation',
    'procedure TW.Execute;',
    'begin',
    '  CoInitialize(nil);',
    '  CreateOleObject(''Excel.Application'');',
    'end;',
    'end.']);
end;

// positive-control: except-only-reraises
procedure TDLV210RuleSmallTest.ExceptOnlyReraises;
begin
  TRuleTextFixture.Check('except-only-reraises', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    'procedure P;',
    'begin',
    '  try',
    '    X;',
    '  except  // HIT',
    '    raise;',
    '  end;',
    '  try',
    '    X;',
    '  except  // HIT',
    '    on E: EFoo do raise;',
    '    on EBar do begin raise; end;',
    '  else',
    '    raise;',
    '  end;',
    '  try',
    '    X;',
    '  except',
    '    on EAbort do raise;',
    '    on E: Exception do Log(E);',
    '  end;',
    '  try',
    '    X;',
    '  except',
    '    on EAbort do ;',
    '  else',
    '    raise;',
    '  end;',
    '  try',
    '    X;',
    '  except',
    '    Rollback;',
    '    raise;',
    '  end;',
    '  try',
    '    X;',
    '  except',
    '    raise EFoo.Create(''a'');',
    '  end;',
    '  try',
    '    X;',
    '  except',
    '    {$IFDEF LOGGING} Log; {$ENDIF}',
    '    raise;',
    '  end;',
    '  try',
    '    X;',
    '  except',
    '  end;',
    '  try',
    '    X;',
    '  finally',
    '    Y;',
    '  end;',
    'end;',
    'end.']);
end;

// positive-control: doc-deprecated-without-directive
procedure TDLV210RuleSmallTest.DocDeprecated;
begin
  TRuleTextFixture.Check('doc-deprecated-without-directive', HIT, [
    'unit uFx;',
    'interface',
    'type',
    '  /// <summary>Deprecated: use TNew.</summary>',
    '  TOld = class  // HIT',
    '    /// <summary>Reads a value.</summary>',
    '    /// <deprecated>use ReadNew</deprecated>',
    '    function Read: Integer;  // HIT',
    '    // Deprecated. Use WriteNew',
    '    procedure Write; virtual;  // HIT',
    '    { @deprecated }',
    '    procedure Old; deprecated ''use New'';',
    '    /// <summary>Replaces the deprecated Old.</summary>',
    '    procedure New;',
    '    /// <summary>Prints what is old, new,',
    '    /// deprecated, and planned.</summary>',
    '    procedure Print;',
    '    // deprecated',
    '',
    '    procedure Later;',
    '    // deprecated methods are listed in the manual',
    '    procedure Listed;',
    '  end;',
    '  // Deprecated, use TNew',
    '  TAlias = TOld deprecated ''use TNew'';',
    '// DEPRECATED - use Q',
    'procedure P;  // HIT',
    'implementation',
    '// Deprecated: use WriteNew',
    'procedure TOld.Write;',
    'begin',
    'end;',
    'end.']);
end;

// positive-control: repeated-word
procedure TDLV210RuleSmallTest.RepeatedWord;
begin
  TRuleTextFixture.Check('repeated-word', HIT, [
    'unit uFx;',
    'interface',
    'implementation',
    '{ This explains the the value }  // HIT',
    'procedure P;',
    'begin',
    '  ShowMessage(''The file can not be be opened'');  // HIT',
    '  ShowMessage(''It says that that had had no effect'');',
    '  ShowMessage(''log in in the morning, or or-else'');',
    '  // if the theme is on, off of often; this is not NOT FOUND, and and/or in the The Hague',
    '  for for_:= 1 to 2 do X;',
    '  for I:= 1 to 2 do',
    '  begin',
    '  end;  // for',
    '  for I:= 1 to 2 do X;  // drag To to taste',
    '  { end;  // for',
    '  for I:= 1 to 2 do X; }',
    '  { A long comment',
    '    that returns to',
    '    to the caller }',
    'end;',
    'end.'], 19);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210RuleSmallTest);

end.
