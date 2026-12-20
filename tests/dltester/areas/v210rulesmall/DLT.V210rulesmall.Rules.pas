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

initialization
  TDUnitX.RegisterTestFixture(TDLV210RuleSmallTest);

end.
