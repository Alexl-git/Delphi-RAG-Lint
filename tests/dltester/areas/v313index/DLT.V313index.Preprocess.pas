unit DLT.V313index.Preprocess;

/// <summary>2.13 INDEX313: scoped enumerations in Declared(), and the names in IF directives as references, which usages, the
/// unused rules and rename read; the uses a for..in implies; an include that appears nearer than the one found.</summary>
/// <remarks>Category v313index. Every expected answer about a declaration is the answer of dcc64 37.0 for the same sources.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One index per fixture folder; every check reads one row of it or one answer.</summary>
  [TestFixture]
  [Category('v313index')]
  TDLTV313indexPreprocessTest = class
  strict private
    FRec: TC4Rec;
    procedure CheckRows(const ARows: TArray<string>; const AAnswer: string);
    procedure CheckEnums(AFx: TC4Fx);
    procedure CheckNames(AFx: TC4Fx);
    procedure CheckRename(AFx: TC4Fx);
    procedure CheckLoops(AFx: TC4Fx);
    procedure CheckBareInclude(AFx: TC4Fx);
    procedure CheckNearer(AFx: TC4Fx; const AWay: string; const AIndexArgs: TArray<string>);
  public
    /// <summary>Indexes the fixtures and records all checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V313indexPreprocessCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils;

const
  FIXTURES  = 'tests\dltester\areas\v313index\fixtures\pp\';
  SHOWN_OUT = 6000;   { characters of the tool output in a failure message }
  ABSENT    = '!';    { before a text that must not be there }

  { uSame.pas, uFar.pas: a routine stands under IF Declared(value); uDot.pas: a constant does. dcc asks for the name in front of a dot
    only, unless that is a unit. }
  CT_ENUMS: TArray<string> = [
    'enum-before-the-switch=HasBefore',
    'enum-switched-behind-the-bracket=!HasInside',
    'enum-switched-behind-the-first-value=!HasLate',
    'enum-switched-off=HasOff',
    'enum-pushed-and-off=HasPushed',
    'enum-popped=!HasPopped',
    'enum-switch-in-a-list=!HasListed',
    'enum-switch-in-dead-branch=HasDead',
    'enum-switch-in-include=!HasIncluded',
    'enum-of-other-unit-scoped=!FarScoped',
    'enum-of-other-unit-plain=FarPlain',
    'enum-of-other-unit-set-of=FarSetOf',
    'library-plain-value=LibPlainBare',
    'library-scoped-value=!LibScopedBare',
    'library-scoped-value-behind-unit=!LibScopedUnitBare',
    'library-scoped-value-behind-type=LibScopedDotted',
    'library-scoped-value-behind-unit-and-type=LibScopedFull',
    'library-plain-value-behind-unit-and-type=LibPlainFull',
    'own-value-behind-type=OwnDotted',
    'own-type-with-missing-value=OwnNoSuch',
    'other-value-behind-type=OtherDotted',
    'other-value-behind-unit-and-type=OtherFull',
    'other-plain-value-behind-unit-and-type=OtherPlainFull',
    'other-scoped-value-behind-unit=!OtherUnitBare'];
  { file, line, column, name and declaration of the references that stand in directives }
  CT_NAMES: TArray<string> = [
    'if-constant=uT.pas 10:6 LEVEL uK.LEVEL',
    'elseif-constant=uT.pas 12:11 LEVEL uK.LEVEL',
    'elseif-second-constant=uT.pas 12:26 FEATURE_ON uK.FEATURE_ON',
    'if-constant-wins-over-define=uT.pas 19:6 BOTH uK.BOTH',
    'if-constant-behind-unit=uT.pas 20:9 LEVEL uK.LEVEL',
    'if-declared-type=uT.pas 22:13 TKnown uK.TKnown',
    'if-declared-routine=uT.pas 23:14 KnownProc uK.KnownProc',
    'if-declared-variable-behind-unit=uT.pas 23:42 KnownVar uK.KnownVar',
    'if-declared-constant=uT.pas 25:15 LIMIT uK.LIMIT',
    'if-in-include=cond.inc 1:6 LEVEL uK.LEVEL',
    'if-in-include-once=count cond.inc 1',
    'if-of-dead-branch=!uT.pas 26:',
    'if-define-gives-no-row=!ONLYDEFINE',
    'if-compiler-constant-gives-no-row=!CompilerVersion',
    'if-unknown-gives-no-row=!Nowhere'];
  CT_RENAME: TArray<string> = [
    'rename-refuses-dead-branch', 'rename-refused-writes-nothing', 'rename-writes-directives', 'rename-keeps-the-define', 'rename-compiles-to-the-same',
    'rename-refuses-taken-name'];
  { Loops.pas: line, name and receiver of the three uses that a for..in over a value implies }
  CT_LOOPS: TArray<string> = [
    'for-over-numbers=!35 ',
    'for-over-text=!36 ',
    'for-over-numbers-in-brackets=!37 ',
    'for-over-instance=38 GetEnumerator Loops.TBag.GetEnumerator',
    'for-over-instance-step=38 MoveNext Loops.TStep.MoveNext',
    'for-over-instance-value=38 Current Loops.TStep.GetCurrent',
    'for-over-string-variable=39 GetEnumerator'];
  { An include that starts inside the type section of its host. KNOWN GAP, pinned: without its own word `type` it is parsed as if that
    section were not open, and its first type is lost; the control has the word. Turn the pin round with the repair. }
  CT_BARE: TArray<string> = [
    'bare-include-known-gap-type-is-lost=!TIncl',
    'bare-include-control-with-type=headed.inc 2 THeaded',
    'bare-include-control-after=uB.pas 5 TAfter'];
  CT_NEARER: TArray<string> = [
    'nearer-project-first', 'nearer-project-unchanged', 'nearer-project-follows', 'nearer-folder-first', 'nearer-folder-unchanged', 'nearer-folder-follows'];

function IdsOf(const ARows: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var Row: string in ARows do Result:= Result + [Row.Split(['='])[0]];
end;

{ ARows: id=what must stand in AAnswer behind [; ABSENT before it = must not stand there. }
procedure TDLTV313indexPreprocessTest.CheckRows(const ARows: TArray<string>; const AAnswer: string);
begin
  for var Row: string in ARows do
  begin
    var Wanted: string:= Row.Substring(Row.IndexOf('=') + 1);
    var Absent: Boolean:= Wanted.StartsWith(ABSENT);
    { an empty answer is no answer: "not there" would hold for it }
    var Found: Boolean:= if Absent then AAnswer.Contains(Wanted.Substring(1)) else AAnswer.Contains('[' + Wanted);
    FRec.Add(Row.Split(['='])[0], (Found <> Absent) and AAnswer.Contains('['), 'wanted ' + Wanted + ' in ' + Copy(AAnswer, 1, SHOWN_OUT));
  end;
end;

procedure TDLTV313indexPreprocessTest.CheckEnums(AFx: TC4Fx);
begin
  AFx.Run(['index', AFx.P('lib'), '--db', AFx.P('lib.sqlite'), '--deep']);
  AFx.Run(['index', '--project', AFx.P('enums\P5.dpr'), '--db', AFx.P('enums.sqlite'), '--library-db', AFx.P('lib.sqlite')]);
  CheckRows(CT_ENUMS, AFx.Run(['sql', '--db', AFx.P('enums.sqlite'), '--query', 'SELECT ''['' || name || '']'' AS r FROM symbols WHERE kind = ''procedure'' OR kind LIKE ''const%''']).Out);
end;

procedure TDLTV313indexPreprocessTest.CheckNames(AFx: TC4Fx);
const
  FILE_NAME = 'replace(f.path, ''%s'', '''')';
begin
  AFx.Run(['index', '--project', AFx.P('names\P4.dproj'), '--db', AFx.P('names.sqlite'), '--library-db', AFx.P('lib.sqlite')]);
  var Name: string:= Format(FILE_NAME, [AFx.P('names') + '\']);
  CheckRows(CT_NAMES, AFx.Run(['sql', '--db', AFx.P('names.sqlite'), '--limit', '0', '--query',
    'SELECT ''['' || ' + Name + ' || '' '' || r.start_line || '':'' || r.start_col || '' '' || r.name_text || '' '' || COALESCE(s.qualified_name, ''-'') || '']'' AS r ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id WHERE f.path LIKE ''%uT.pas'' OR f.path LIKE ''%.inc'' UNION ALL ' +
    'SELECT ''[count '' || ' + Name + ' || '' '' || count(*) || '']'' FROM refs r JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%.inc'' GROUP BY f.path']).Out);
end;

{ All places or none: a name in a branch this build leaves out stops the rename; without that branch every directive is written, and the
  compiler of the check build says that each still finds its constant. }
procedure TDLTV313indexPreprocessTest.CheckRename(AFx: TC4Fx);
const
  DEAD_LINE = '{$IFDEF NEVERSET} {$IF LEVEL = 5} {$IFEND} {$ENDIF}';

  function Renamed(const AFrom, ATo: string): string;
  begin
    Result:= AFx.Run(['rename', '--kind', 'symbol', '--name', AFrom, '--to', ATo, '--apply', '--no-backup', '--db', AFx.P('names.sqlite'),
      '--library-db', AFx.P('lib.sqlite'), '--project', AFx.P('names\P4.dproj')]).Out;
  end;

begin
  var Said: string:= Renamed('uK.LEVEL', 'DEPTH');
  FRec.Add('rename-refuses-dead-branch', Said.Contains('no-ref-occurrence') and Said.Contains('uT.pas:26:24'), Copy(Said, 1, SHOWN_OUT));
  FRec.Add('rename-refused-writes-nothing', AFx.Text('names\uK.pas').Contains('LEVEL = 0'), AFx.Text('names\uK.pas'));

  Said:= Renamed('uK.TKnown', 'BOTH');
  FRec.Add('rename-refuses-taken-name', AFx.Text('names\uK.pas').Contains('TKnown = class'), Copy(Said, 1, SHOWN_OUT));

  AFx.Put('names\uT.pas', AFx.Text('names\uT.pas').Replace(DEAD_LINE, ''));
  AFx.Run(['index', '--project', AFx.P('names\P4.dproj'), '--db', AFx.P('names.sqlite'), '--library-db', AFx.P('lib.sqlite')]);
  Said:= Renamed('uK.LEVEL', 'DEPTH');
  var Now: string:= AFx.Text('names\uT.pas') + AFx.Text('names\cond.inc') + AFx.Text('names\uK.pas');
  FRec.Add('rename-writes-directives', Now.Contains('{$IF DEPTH > 1}') and Now.Contains('{$ELSEIF (DEPTH = 0)') and Now.Contains('{$IF uK.DEPTH = 0}') and
    Now.Contains('{$IF DEPTH = 0}') and not Now.Contains('LEVEL'), Copy(Said + Now, 1, SHOWN_OUT));
  FRec.Add('rename-compiles-to-the-same', Said.Contains('proof: build 2'), Copy(Said, 1, SHOWN_OUT));

  { Defined(BOTH) asks for the define of that name, which keeps it }
  AFx.Put('names\uT.pas', AFx.Text('names\uT.pas').Replace('{$IF BOTH = 1}', '{$IF Defined(BOTH) and (BOTH = 1)}'));
  AFx.Run(['index', '--project', AFx.P('names\P4.dproj'), '--db', AFx.P('names.sqlite'), '--library-db', AFx.P('lib.sqlite')]);
  Said:= Renamed('uK.BOTH', 'PAIR');
  FRec.Add('rename-keeps-the-define', AFx.Text('names\uT.pas').Contains('{$IF Defined(BOTH) and (PAIR = 1)}'), Copy(Said, 1, SHOWN_OUT));
end;

procedure TDLTV313indexPreprocessTest.CheckLoops(AFx: TC4Fx);
begin
  AFx.Run(['index', AFx.P('loops'), '--db', AFx.P('loops.sqlite'), '--deep', '--library-db', AFx.P('lib.sqlite')]);
  CheckRows(CT_LOOPS, AFx.Run(['sql', '--db', AFx.P('loops.sqlite'), '--query', 'SELECT ''['' || r.start_line || '' '' || r.name_text || '' '' || COALESCE(t.qualified_name, s.qualified_name, ''-'') || '']'' AS r ' +
    'FROM refs r LEFT JOIN call_edges c ON c.ref_id = r.id LEFT JOIN symbols t ON t.id = c.target_symbol_id LEFT JOIN symbols s ON s.id = r.symbol_id ' +
    'WHERE r.start_line > 34 AND r.name_text IN (''GetEnumerator'', ''MoveNext'', ''Current'')']).Out);
end;

procedure TDLTV313indexPreprocessTest.CheckBareInclude(AFx: TC4Fx);
begin
  AFx.Run(['index', '--project', AFx.P('bare\B.dpr'), '--db', AFx.P('bare.sqlite'), '--library-db', AFx.P('lib.sqlite')]);
  CheckRows(CT_BARE, AFx.Run(['sql', '--db', AFx.P('bare.sqlite'), '--query', 'SELECT ''['' || replace(f.path, ''' + AFx.P('bare') + '\'', '''') || '' '' || s.start_line || '' '' || s.name || '']'' AS r ' +
    'FROM symbols s JOIN files f ON f.id = s.file_id']).Out);
end;

{ The unit finds opt.inc one folder up; then a file of that name appears beside the unit. }
procedure TDLTV313indexPreprocessTest.CheckNearer(AFx: TC4Fx; const AWay: string; const AIndexArgs: TArray<string>);

  function Indexed: string;
  begin
    Result:= AFx.Run(AIndexArgs + ['--db', AFx.P(AWay + '.sqlite')]).Out;
  end;

  function Declared: string;
  begin
    Result:= AFx.Run(['sql', '--db', AFx.P(AWay + '.sqlite'), '--query', 'SELECT ''['' || name || '']'' AS r FROM symbols WHERE kind = ''procedure''']).Out;
  end;

begin
  Indexed;
  FRec.Add('nearer-' + AWay + '-first', Declared.Contains('[High1]'), Declared);
  var Again: string:= Indexed;
  FRec.Add('nearer-' + AWay + '-unchanged', Again.Contains('skipped 3 up-to-date'), Copy(Again, 1, SHOWN_OUT));
  AFx.Put(AWay + '\sub\opt.inc', '{ defines nothing }'#13#10);
  Again:= Indexed;
  FRec.Add('nearer-' + AWay + '-follows', Declared.Contains('[Low1]') and not Declared.Contains('[High1]'), Declared + Copy(Again, 1, SHOWN_OUT));
end;

procedure TDLTV313indexPreprocessTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v313indexpp');
  try
    for var Folder: string in ['lib', 'enums', 'names', 'loops', 'bare'] do Fx.CopyFixture(FIXTURES + Folder, Folder);
    for var Folder: string in ['project', 'folder'] do Fx.CopyFixture(FIXTURES + 'near', Folder);
    CheckEnums(Fx);
    CheckNames(Fx);
    CheckRename(Fx);
    CheckLoops(Fx);
    CheckBareInclude(Fx);
    CheckNearer(Fx, 'project', ['index', '--project', Fx.P('project\N.dpr'), '--library-db', Fx.P('lib.sqlite')]);
    CheckNearer(Fx, 'folder', ['index', Fx.P('folder')]);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV313indexPreprocessTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV313indexPreprocessTest.V313indexPreprocessCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V313indexPreprocessCheck', IdsOf(CT_ENUMS) + IdsOf(CT_NAMES) + CT_RENAME + IdsOf(CT_LOOPS) + IdsOf(CT_BARE) + CT_NEARER);
  TDUnitX.RegisterTestFixture(TDLTV313indexPreprocessTest);

end.
