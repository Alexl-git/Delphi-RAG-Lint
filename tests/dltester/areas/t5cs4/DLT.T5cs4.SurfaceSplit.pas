unit DLT.T5cs4.SurfaceSplit;

/// <summary>Twin of tests\plugin\run_surface_split.ps1: DragLint.Plugin.SurfaceSplit tells an interface edit from an implementation edit in an unsaved buffer and TFanOutGate turns that into the fan-out launch decision (SurfaceSplitTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.SurfaceSplit.pas).</summary>
/// <remarks>40 tests: the 39 checks of SurfaceSplitTests.dpr (an unhandled exception is recorded as a failed check, as the program does). Q1 builds the program as a child with -$Q+ -$R+ like the runner (the in-process checks run without them). Category t5cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_surface_split.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4SurfaceSplitTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs the program's checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs4SurfaceSplitCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  DLT.T5cs4.Common,
  System.SysUtils,
  System.Classes,
  DragLint.Plugin.SurfaceSplit;

const
  CHECKS = 40;

procedure Check(const AName: string; ACond: Boolean; const ADetail: string = '');
begin
  S3Check(AName + (if ADetail <> '' then ' (' + ADetail + ')' else ''), ACond);
end;

{ ---- SurfaceSplitTests.dpr declarations, verbatim ---- }

{ Source text from lines, CRLF-joined -- the encoding real buffers arrive in. }
function U(const ALines: array of string): string;
var
  SB: TStringBuilder;
  i : Integer       ;
begin
  SB:= TStringBuilder.Create;
  try
    for i:= Low(ALines) to High(ALines) do SB.Append(ALines[i]).Append(#13#10);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function Q: string;
begin
  Result:= '''';
end;

{ ---- 1..8: where the split lands ------------------------------------------ }

procedure TestPlainUnit;
var
  Src, Half: string;
begin
  Src:= U(['unit uA;', '', 'interface', '', 'procedure P;', '',
           'implementation', '', 'procedure P; begin end;', '', 'end.']);
  Half:= InterfaceHalf(Src);
  Check('1a the interface half starts at the interface keyword',
        Copy(Half, 1, 9) = 'interface', 'got: [' + Copy(Half, 1, 30) + ']');  // dl:ok magic-literal@72f6 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('1b it contains the declaration', Pos('procedure P;', Half) > 0, Half);  // dl:ok pos-for-contains@d91b -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('1c it stops before the body', Pos('begin end', Half) = 0, Half);  // dl:ok pos-for-contains@fa47 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
end;

{ 2..5 EACH TEST THE DECOY IN BOTH POSITIONS, and the two positions catch
  different bugs. This is not thoroughness for its own sake -- the `a` variants
  ALONE were measured NOT to discriminate.

    BEFORE the real keyword ("a") -- catches first-match-wins. Last-match-wins
      already survives it, so with the shipped rule these pass even if the
      scanner reads comments as code. Mutation M1 proved exactly that: deleting
      the line-comment state left all four green.
    AFTER the real keyword ("b") -- catches a scanner that reads comments and
      strings as code. Last-match-wins then splits at the DECOY, dragging the
      whole implementation into the interface half, and the fan-out fires on
      every body keystroke. This is the common shape in real code: a comment
      inside an implementation section that mentions the word. }

procedure TestKeywordInLineComment;
var
  Src: string;
begin
  Src:= U(['unit uA;', 'interface', '// implementation detail: not a split point',
           'procedure P;', 'implementation', 'procedure P; begin end;', 'end.']);
  Check('2a a // comment BEFORE the keyword does not split early',
        Pos('procedure P;', InterfaceHalf(Src)) > 0,  // dl:ok pos-for-contains@1428 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        'split fired on the comment, so the declaration was lost to the impl half');

  Src:= U(['unit uA;', 'interface', 'procedure P;', 'implementation',
           'procedure P; begin end;',
           '// a note about the implementation, after the real keyword', 'end.']);
  Check('2b a // comment AFTER the keyword does not split late',
        Pos('begin end', InterfaceHalf(Src)) = 0,  // dl:ok pos-for-contains@ff56 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        'the comment became the split point -- every body edit now fans out');
end;

procedure TestKeywordInBraceComment;
var
  Src: string;
begin
  Src:= U(['unit uA;', 'interface', '{ see the implementation below }',
           'procedure P;', 'implementation', 'procedure P; begin end;', 'end.']);
  Check('3a a brace comment BEFORE the keyword does not split early',
        Pos('procedure P;', InterfaceHalf(Src)) > 0, InterfaceHalf(Src));  // dl:ok pos-for-contains@7518 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts

  Src:= U(['unit uA;', 'interface', 'procedure P;', 'implementation',
           'procedure P; begin end;', '{ that was the implementation }', 'end.']);
  Check('3b a brace comment AFTER the keyword does not split late',
        Pos('begin end', InterfaceHalf(Src)) = 0, InterfaceHalf(Src));  // dl:ok pos-for-contains@2242 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
end;

procedure TestKeywordInParenComment;  // dl:ok duplicate-code@7fe2 -- REVIEWED 2026-12-07 DTEST5C: two ported test programs share the block; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
var
  Src: string;
begin
  Src:= U(['unit uA;', 'interface', '(* implementation notes *)',
           'procedure P;', 'implementation', 'procedure P; begin end;', 'end.']);
  Check('4a a (* *) comment BEFORE the keyword does not split early',
        Pos('procedure P;', InterfaceHalf(Src)) > 0, InterfaceHalf(Src));  // dl:ok pos-for-contains@7518 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts

  Src:= U(['unit uA;', 'interface', 'procedure P;', 'implementation',
           'procedure P; begin end;', '(* implementation notes *)', 'end.']);
  Check('4b a (* *) comment AFTER the keyword does not split late',
        Pos('begin end', InterfaceHalf(Src)) = 0, InterfaceHalf(Src));  // dl:ok pos-for-contains@2242 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
end;

procedure TestKeywordInStringLiteral;
var
  Src: string;
begin
  Src:= U(['unit uA;', 'interface', 'const',
           '  Msg = ' + Q + 'implementation' + Q + ';',
           'procedure P;', 'implementation', 'procedure P; begin end;', 'end.']);
  Check('5a a string literal BEFORE the keyword does not split early',
        Pos('procedure P;', InterfaceHalf(Src)) > 0, InterfaceHalf(Src));  // dl:ok pos-for-contains@7518 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts

  Src:= U(['unit uA;', 'interface', 'procedure P;', 'implementation',
           'procedure P; begin end;',
           'const Msg = ' + Q + 'implementation' + Q + ';', 'end.']);
  Check('5b a string literal AFTER the keyword does not split late',
        Pos('begin end', InterfaceHalf(Src)) = 0, InterfaceHalf(Src));  // dl:ok pos-for-contains@2242 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
end;

procedure TestKeywordAsIdentifierPrefix;
var
  Src: string;
begin
  Src:= U(['unit uA;', 'interface', 'type', '  TImplementationKind = (ikA, ikB);',
           'procedure P;', 'implementation', 'procedure P; begin end;', 'end.']);
  Check('6 an identifier merely CONTAINING the keyword does not split',
        Pos('procedure P;', InterfaceHalf(Src)) > 0, InterfaceHalf(Src));  // dl:ok pos-for-contains@7518 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
end;

procedure TestNoImplementation;
var
  Src: string;
begin
  Src:= U(['unit uA;', 'interface', 'procedure P;']);
  Check('7 a buffer with no implementation is ALL interface (conservative)',
        Pos('procedure P;', InterfaceHalf(Src)) > 0,  // dl:ok pos-for-contains@1428 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        'a buffer this scanner cannot read must still fan out on edits');
end;

procedure TestConditionalCandidates;
var
  Src, Half            : string ;
  IfaceAt, ImplAt, Cand: Integer;
begin
  { 8a THE SAFE DIRECTION: a candidate inside a disabled branch BEFORE the real
    one. First-match-wins would split here and lose ALL the real interface. }
  Src:= U(['unit uA;', 'interface', '{$IFDEF NEVER}', 'implementation', '{$ENDIF}',
           'procedure P;', 'implementation', 'procedure P; begin end;', 'end.']);
  FindSplit(Src, IfaceAt, ImplAt, Cand);
  Half:= InterfaceHalf(Src);
  Check('8a two candidates are counted', Cand = 2, Format('candidates=%d', [Cand]));
  Check('8b the LAST candidate wins, so the declaration stays in the interface half',
        Pos('procedure P;', Half) > 0,  // dl:ok pos-for-contains@c43c -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        'first-match-wins would silently drop every interface edit after the dead branch');

  { 8c THE COST OF THAT CHOICE, asserted so it is a decision and not a
    surprise: a candidate in a dead branch AFTER the real one splits late, and
    implementation text ends up in the interface half. The gate then over-fires
    on bodies in this one unit. That is the price of never missing. }
  Src:= U(['unit uA;', 'interface', 'procedure P;', 'implementation',
           'procedure P; begin end;', '{$IFDEF NEVER}', 'implementation', '{$ENDIF}',
           'end.']);
  Half:= InterfaceHalf(Src);
  Check('8c a dead branch AFTER the real one splits late -- over-fires, never misses',
        Pos('begin end', Half) > 0,  // dl:ok pos-for-contains@6678 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        'if this ever goes green the other way, check that 8b still holds');
end;

procedure TestUnterminatedLiteral;
var
  Src: string;
begin
  { A buffer mid-edit. One stray quote must not swallow the rest of the unit. }
  Src:= U(['unit uA;', 'interface', 'const', '  Msg = ' + Q + 'oops',
           'procedure P;', 'implementation', 'procedure P; begin end;', 'end.']);
  Check('9 an unterminated literal ends at the line break, not at EOF',
        Pos('begin end', InterfaceHalf(Src)) = 0,  // dl:ok pos-for-contains@ff56 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        'the stray quote hid the real implementation keyword');
end;

{ ---- 10..12: what moves the hash ------------------------------------------ }

procedure TestHashSensitivity;
var
  Base, Body, Iface, Header: string;
begin
  Base:= U(['unit uA;', '', 'interface', '', 'procedure P;', '',
            'implementation', '', 'procedure P; begin Sleep(1); end;', '', 'end.']);
  Body:= U(['unit uA;', '', 'interface', '', 'procedure P;', '',
            'implementation', '', 'procedure P; begin Sleep(999); end;', '', 'end.']);
  Iface:= U(['unit uA;', '', 'interface', '', 'procedure P(X: Integer);', '',
             'implementation', '', 'procedure P; begin Sleep(1); end;', '', 'end.']);
  Header:= U(['unit uA;', '{ a note nobody outside this file can see }', 'interface', '',
              'procedure P;', '', 'implementation', '', 'procedure P; begin Sleep(1); end;',
              '', 'end.']);

  Check('10 NEGATIVE CONTROL: an implementation body edit does not move the hash',
        InterfaceHalfHash(Base) = InterfaceHalfHash(Body),
        'the fan-out would fire on every keystroke inside a method');
  Check('11 POSITIVE CONTROL: an interface edit does move the hash',
        InterfaceHalfHash(Base) <> InterfaceHalfHash(Iface),
        'without this, case 10 is equally true of a hash that never moves');
  Check('12 a comment above the interface keyword does not move the hash',
        InterfaceHalfHash(Base) = InterfaceHalfHash(Header),
        'editing the unit header would fan out');
end;

{ ---- 13..19: the gate ------------------------------------------------------ }

const
  IDLE = 2000;

procedure TestGate;
var
  G      : TFanOutGate;
  Gen    : Integer    ;
  Base, Body, Iface, Iface2: string;
begin
  Base := U(['unit uA;', 'interface', 'procedure P;', 'implementation',
             'procedure P; begin Sleep(1); end;', 'end.']);
  Iface:= U(['unit uA;', 'interface', 'procedure P(X: Integer);', 'implementation',
             'procedure P; begin Sleep(1); end;', 'end.']);
  { Body MUST differ from Iface only below the split. Built from Iface, not
    from Base: a body variant of the WRONG interface is an interface change,
    and case 16 would then be measuring the opposite of what it claims. }
  Body := U(['unit uA;', 'interface', 'procedure P(X: Integer);', 'implementation',
             'procedure P; begin Sleep(2); end;', 'end.']);
  Iface2:=U(['unit uA;', 'interface', 'procedure P(X, Y: Integer);', 'implementation',
             'procedure P; begin Sleep(1); end;', 'end.']);

  G.Reset;  // dl:ok maybe-used-before-assignment@a1ee -- REVIEWED 2026-12-07 DTEST5C: false positive on a var / out argument the callee assigns; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Gen:= -1;
  Check('13 first sight of a file baselines and does NOT launch',  // dl:ok maybe-used-before-assignment@3684 -- REVIEWED 2026-12-07 DTEST5C: false positive on a var / out argument the callee assigns; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        not G.Consider('uA.pas', Base, 1000, IDLE, Gen),
        'arriving on a tab is not editing it');

  { 14 -- still settling. The edit is seen at t=2000; a launch before t=4000
    would mean the debounce is not there. }
  Check('14a an interface edit does not launch immediately',
        not G.Consider('uA.pas', Iface, 2000, IDLE, Gen), 'no debounce');  // dl:ok large-magic-number@2668 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('14b nor part-way through the idle period',
        not G.Consider('uA.pas', Iface, 3500, IDLE, Gen), 'debounce too short');  // dl:ok large-magic-number@10d1 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('14c it launches once the interface half has held still',
        G.Consider('uA.pas', Iface, 4100, IDLE, Gen), 'the edit never fanned out');  // dl:ok large-magic-number@7925 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('14d and reports a generation', Gen = 1, Format('generation=%d', [Gen]));

  Check('15 it does not launch again with nothing changed',
        not G.Consider('uA.pas', Iface, 9000, IDLE, Gen),  // dl:ok large-magic-number@76b4 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        'one edit would fan out on every poll for as long as you looked at it');

  { 16 -- THE ONE THAT DECIDES WHETHER THE FEATURE STAYS SWITCHED ON. }
  Check('16a an implementation edit does not launch, however long it idles',
        not G.Consider('uA.pas', Body, 12000, IDLE, Gen), 'body edits fan out');  // dl:ok large-magic-number@f33a -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('16b nor on a later poll',
        not G.Consider('uA.pas', Body, 20000, IDLE, Gen), 'body edits fan out');  // dl:ok large-magic-number@6735 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts

  { 17 -- a different file re-baselines rather than launching. }
  Check('17a switching file does not launch',
        not G.Consider('uB.pas', Iface, 21000, IDLE, Gen), 'tab switch fanned out');  // dl:ok large-magic-number@449c -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('17b and the new file still fans out on ITS first real edit',
        not G.Consider('uB.pas', Iface2, 21500, IDLE, Gen) and  // dl:ok large-magic-number@9888 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
            G.Consider('uB.pas', Iface2, 24000, IDLE, Gen),  // dl:ok large-magic-number@86ed -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        'the reset left the new file permanently gated off');
end;

{ 18 -- the last-fingerprint short-circuit, and it takes an A-B-A-B sequence to
  exercise at all. The mark names ONE shape: the one that was on screen when the
  engine repeated its previous answer. Coming straight back to it is already
  blocked by "nothing new since the last launch", so the mark only earns its
  keep after an intervening launch for a different shape -- edit, undo, edit,
  undo, which is what a developer actually does.

  Getting that sequence wrong is how this test first failed: driven to B instead
  of back to A, it asserted a short-circuit on a shape that was never marked,
  and the code was right. }
procedure TestSilentShape;
var
  G      : TFanOutGate;
  Gen    : Integer    ;
  A, B, C: string     ;

  { Edit to ASrc and let it settle; returns whether it launched. }
  function EditAndSettle(const ASrc: string; ABase: Cardinal): Boolean;
  begin
    G.Consider('uA.pas', ASrc, ABase, IDLE, Gen);
    Result:= G.Consider('uA.pas', ASrc, ABase + IDLE + 500, IDLE, Gen);  // dl:ok large-magic-number@0a81, magic-literal@0a81 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  end;

begin
  A:= U(['unit uA;', 'interface', 'procedure P;', 'implementation', 'end.']);
  B:= U(['unit uA;', 'interface', 'procedure P(X: Integer);', 'implementation', 'end.']);
  C:= U(['unit uA;', 'interface', 'procedure P(X, Y: Integer);', 'implementation', 'end.']);

  G.Reset;
  G.Consider('uA.pas', A, 1000, IDLE, Gen);            { baseline }

  Check('18a the first change launches', EditAndSettle(B, 2000));  // dl:ok large-magic-number@d9bf, magic-literal@d9bf -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  G.NoteFingerprint('f1');

  Check('18b back to the original shape launches -- no answer has repeated yet',
        EditAndSettle(A, 10000));  // dl:ok large-magic-number@70d2, magic-literal@70d2 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  G.NoteFingerprint('f1');   { the SAME answer twice -> shape A yields nothing new }

  Check('18c an intervening shape still launches', EditAndSettle(B, 20000));  // dl:ok large-magic-number@745b, magic-literal@745b -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  G.NoteFingerprint('f2');

  Check('18d undoing back to the marked shape does NOT re-run it',
        not EditAndSettle(A, 30000),  // dl:ok large-magic-number@c7ea, magic-literal@c7ea -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        'the undo paid the engine again for an answer already known');

  Check('18e POSITIVE CONTROL: a shape that was never marked still launches',
        EditAndSettle(C, 40000),  // dl:ok large-magic-number@8c37, magic-literal@8c37 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        'the short-circuit gated the file off entirely -- worse than not having it');
end;


{ A LAUNCH THE CALLER COULD NOT START MUST NOT BE LOST.

  Consider COMMITS when it answers True -- it advances the launched-shape marker
  so one edit cannot fire twice. If the caller then declines (the fan-out worker
  is still unwinding from a previous run) that commit makes the edit VANISH:
  every later poll reports "interface unchanged since the last launch" and the
  change is never fanned out at all.

  MEASURED IN PRODUCTION 2026-09-11, which is why this test exists: a 6m22s
  tier-3 compile held the worker while two consecutive interface edits were
  authorised and then declined. Both were lost, and the owner saw "nothing
  changes for ten minutes". }
procedure TestUndoLaunch;
var
  G       : TFanOutGate;
  Gen     : Integer    ;
  FirstGen: Integer    ;
  Tick    : UInt64     ;
  A, B    : string     ;
begin
  A:= 'unit U; interface procedure One; implementation procedure One; begin end; end.';
  B:= 'unit U; interface procedure Two; implementation procedure Two; begin end; end.';

  G.Reset;  // dl:ok maybe-used-before-assignment@a1ee -- REVIEWED 2026-12-07 DTEST5C: false positive on a var / out argument the callee assigns; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Tick:= 100000;  // dl:ok large-magic-number@c5bc, magic-literal@c5bc -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  G.Consider('U.pas', A, Tick, 2000, Gen);  // dl:ok large-magic-number@4d50, maybe-used-before-assignment@4d50 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: false positive on a var / out argument the callee assigns; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Inc(Tick, 10);  // dl:ok magic-literal@ce11 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  G.Consider('U.pas', B, Tick, 2000, Gen);  // dl:ok large-magic-number@8d90, maybe-used-before-assignment@8d90 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: false positive on a var / out argument the callee assigns; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Inc(Tick, 3000);  // dl:ok large-magic-number@8aa6, magic-literal@8aa6 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('19a the settled interface change launches',  // dl:ok maybe-used-before-assignment@3b6b -- REVIEWED 2026-12-07 DTEST5C: false positive on a var / out argument the callee assigns; ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        G.Consider('U.pas', B, Tick, 2000, Gen) and (Gen > 0));  // dl:ok large-magic-number@3fe6 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts

  G.UndoLaunch;   { the caller could not start it }

  Inc(Tick, 3000);  // dl:ok large-magic-number@8aa6, magic-literal@8aa6 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('19b after UndoLaunch the SAME shape launches again',
        G.Consider('U.pas', B, Tick, 2000, Gen),  // dl:ok large-magic-number@461f -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        'without this the edit is lost forever: ' + G.LastWhy);

  Inc(Tick, 3000);  // dl:ok large-magic-number@8aa6, magic-literal@8aa6 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('19c NEGATIVE CONTROL: a launch that STANDS goes quiet again',
        not G.Consider('U.pas', B, Tick, 2000, Gen),  // dl:ok large-magic-number@7cd1 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
        G.LastWhy);

  G.Reset;
  Tick:= 500000;  // dl:ok large-magic-number@fab8, magic-literal@fab8 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  G.Consider('V.pas', A, Tick, 2000, Gen);  // dl:ok large-magic-number@a671 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Inc(Tick, 10);  // dl:ok magic-literal@ce11 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  G.Consider('V.pas', B, Tick, 2000, Gen);  // dl:ok large-magic-number@c15b -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Inc(Tick, 3000);  // dl:ok large-magic-number@8aa6, magic-literal@8aa6 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  G.Consider('V.pas', B, Tick, 2000, Gen);  // dl:ok large-magic-number@c15b -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  FirstGen:= Gen;
  G.UndoLaunch;
  Inc(Tick, 3000);  // dl:ok large-magic-number@8aa6, magic-literal@8aa6 -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts; REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  G.Consider('V.pas', B, Tick, 2000, Gen);  // dl:ok large-magic-number@c15b -- REVIEWED 2026-12-07 DTEST5C: timeout / size ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  Check('19d the generation is NOT reused after an undo',
        Gen > FirstGen,
        Format('first=%d second=%d', [FirstGen, Gen]));
end;


/// <summary>SurfaceSplitTests.dpr main block, verbatim apart from the console output.</summary>
procedure RunProgram;
begin
  try
      TestPlainUnit;
      TestKeywordInLineComment;
      TestKeywordInBraceComment;
      TestKeywordInParenComment;
      TestKeywordInStringLiteral;
      TestKeywordAsIdentifierPrefix;
      TestNoImplementation;
      TestConditionalCandidates;
      TestUnterminatedLiteral;
      TestHashSensitivity;
      TestGate;
      TestSilentShape;
      TestUndoLaunch;
  except
    on E: Exception do
      S3Check('unhandled ' + E.ClassName + ': ' + E.Message, False);
  end;
end;

/// <summary>The runner's own build: the program compiled with -$Q+ -$R+ (the BPL's overflow and range checks, which DLTester does not have) must pass 39/0 too.</summary>
procedure RunChecked;
begin
  var Code: Integer;
  var Last: string;
  S4BuildRunChecked('tests\SurfaceSplitTests.dpr', 't5cs4surface', Code, Last);
  Check('Q1 the program built with -$Q+ -$R+ passes (39 checks)', (Code = 0) and SameText(Last, '39 passed, 0 failed'), 'exit ' + IntToStr(Code) + ', ' + Last);
end;
procedure TDLT5cs4SurfaceSplitTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Rec:= FRec;
  try
    RunProgram;
    RunChecked;
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs4SurfaceSplitTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs4SurfaceSplitTest.T5cs4SurfaceSplitCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs4SurfaceSplitCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs4SurfaceSplitTest);

end.