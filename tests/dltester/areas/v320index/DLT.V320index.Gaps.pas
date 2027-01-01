unit DLT.V320index.Gaps;

/// <summary>2.20 INDEX320: records written in place as elements of an array or a file, and overloaded routines in an exports clause.</summary>
/// <remarks>Category v320index. One folder with a unit and a library project, indexed once; then once more after a change.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One index; every check reads one row of it.</summary>
  [TestFixture]
  [Category('v320index')]
  TDLTV320indexGapsTest = class
  strict private
    FRec: TC4Rec;
    procedure CheckRows(const ARows: TArray<string>; const AAnswer: string);
    class procedure WriteFiles(AFx: TC4Fx); static;
  public
    /// <summary>Writes and indexes the files and records all checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V320indexGapsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils;

const
  SHOWN_OUT = 9000;  { characters of the tool output in a failure message }
  ABSENT    = '!';   { before a text that must not be there }

  SQL_SYMBOLS = 'SELECT ''['' || s.kind || '' '' || s.qualified_name || '' '' || COALESCE(s.modifiers, '''') || ''|'' || COALESCE(s.signature, '''') || ''|'' || COALESCE(s.impl_start_line, 0) || '']'' AS r ' +
    'FROM symbols s ORDER BY 1';
  SQL_REFS    = 'SELECT ''['' || replace(f.path, rtrim(f.path, replace(f.path, ''\'', '''')), '''') || '':'' || r.start_line || '':'' || r.start_col || '' '' || r.kind || '' '' || r.name_text || ''='' || ' +
    'COALESCE(s.qualified_name, r.external_target, ''-'') || '']'' AS r FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ORDER BY 1';
  SQL_EXPORTS = 'SELECT ''['' || r.name_text || '' '' || r.start_line || '' > '' || s.signature || '']'' AS r FROM refs r JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = ''export'' ORDER BY r.start_line';

  CT_SYMBOLS: TArray<string> = [
    'alias-of-array=[field uTab.TCellArr.A1 public|Integer|0]',
    'alias-of-array-second-field=[field uTab.TCellArr.A2 public|TE|0]',
    'alias-of-file=[field uTab.TFil.B1 public|Integer|0]',
    'alias-of-nested-arrays=[field uTab.TNest.C1 public|Integer|0]',
    'field-of-a-class=[field uTab.TC.FArr.Y public|Integer|0]',
    'constant-table=[field uTab.CTab.D1 public|Integer|0]',
    'constant-table-nested=[field uTab.CNest.E2.E3 public|Integer|0]',
    'local-constant-table=[field uTab.Go.LTab.H1 public|Integer|0]',
    'variable=[field uTab.VDyn.F1 public|Integer|0]',
    'variable-in-a-variable=[field uTab.VDyn.F2.F3 public|TE|0]',
    'local-variable=[field uTab.Go.LV.I1 public|Integer|0]',
    'inline-variable=[field uTab.Go.IV.J1 public|Integer|0]',
    'record-without-array-control=[field uTab.CPlain.P1 public|Integer|0]',
    'no-field-of-the-unit=![field uTab.D1 ',
    'no-field-of-the-class=![field uTab.TC.Y ',
    'unit-variable-control=[var uTab.Y |Integer|0]'];

  CT_REFS: TArray<string> = [
    'unit-variable-in-a-method=[uTab.pas:25:3 write Y=uTab.Y]',
    'element-of-a-field=[uTab.pas:26:11 member-access Y=uTab.TC.FArr.Y]',
    'unit-variable-of-the-same-name=[uTab.pas:32:3 write A1=uTab.A1]',
    'element-of-a-named-array=[uTab.pas:33:12 member-access A1=uTab.TCellArr.A1]',
    'element-of-nested-arrays=[uTab.pas:34:15 member-access C1=uTab.TNest.C1]',
    'element-of-a-constant-table=[uTab.pas:35:17 member-access D1=uTab.CTab.D1]',
    'record-in-a-record=[uTab.pas:36:25 member-access E3=uTab.CNest.E2.E3]',
    'element-of-a-local-table=[uTab.pas:37:17 member-access H1=uTab.Go.LTab.H1]',
    'element-of-an-element=[uTab.pas:38:17 member-access F3=uTab.VDyn.F2.F3]',
    'element-of-a-local=[uTab.pas:39:9 member-access I1=uTab.Go.LV.I1]',
    'element-of-an-inline-variable=[uTab.pas:42:9 member-access J1=uTab.Go.IV.J1]',
    'element-behind-the-unit-name=[uTab.pas:43:22 member-access D1=uTab.CTab.D1]',
    'element-in-with-write=[uTab.pas:40:19 write F1=uTab.VDyn.F1]',
    'element-in-with-over-a-named-array=[uTab.pas:46:26 read A1=uTab.TCellArr.A1]',
    'element-in-with-read=[uTab.pas:45:25 read D1=uTab.CTab.D1]',
    'field-name-in-a-table=[uTab.pas:14:64 record-field D1=uTab.CTab.D1]',
    'field-name-in-a-nested-table=[uTab.pas:15:111 record-field E3=uTab.CNest.E2.E3]',
    'field-name-in-a-local-table=[uTab.pas:29:56 record-field H1=uTab.Go.LTab.H1]',
    'bound-is-read-once=[uTab.pas:15:32 read CMax=uTab.CMax]',
    'index-type-is-used=[uTab.pas:5:20 type_use TE=uTab.TE]',
    'bound-of-an-inline-variable=[uTab.pas:41:20 read CMax=uTab.CMax]'];

  CT_EXPORTS: TArray<string> = [
    'exports-first-overload=[Log 16 > (A: Integer)]',
    'exports-other-overload=[Log 17 > (const A: string; B: Integer = 2)]',
    'exports-var-parameter=[Log 19 > (var A: string)]',
    'exports-control=[Alone 20 > (P: Pointer)]',
    'exports-without-parameters=[Log 21 > (A: Integer)]'];

  CT_MORE: TArray<string> = ['no-parse-error', 'each-place-once', 'later-run-same-symbols', 'later-run-same-links'];

function IdsOf(const ARows: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var Row: string in ARows do Result:= Result + [Row.Split(['='])[0]];
end;

function Lines(const ALines: TArray<string>): string;
begin
  Result:= string.Join(#13#10, ALines) + #13#10;
end;

{ ARows: id=what must stand in AAnswer; ABSENT before it = must not stand there. }
procedure TDLTV320indexGapsTest.CheckRows(const ARows: TArray<string>; const AAnswer: string);
begin
  for var Row: string in ARows do
  begin
    var Wanted: string:= Row.Substring(Row.IndexOf('=') + 1);
    var Absent: Boolean:= Wanted.StartsWith(ABSENT);
    var Found: Boolean:= if Absent then AAnswer.Contains(Wanted.Substring(1)) else AAnswer.Contains(Wanted);
    { an empty answer is no answer: "not there" would hold for it }
    FRec.Add(Row.Split(['='])[0], (Found <> Absent) and AAnswer.Contains('['), 'wanted ' + Wanted + ' in ' + Copy(AAnswer, 1, SHOWN_OUT));
  end;
end;

class procedure TDLTV320indexGapsTest.WriteFiles(AFx: TC4Fx);
begin
  AFx.Put('src\uTab.pas', Lines([
      'unit uTab;', 'interface', 'type', '  TE = (eA, eB);', '  TCellArr = array[TE] of record A1: Integer; A2: TE; end;', '  TFil = file of record B1: Integer; end;',
      '  TNest = array[0..1, 0..2] of packed array of record C1: Integer; end;', '  TC = class', '    FArr: array[0..3] of record Y: Integer; end;', '    procedure Go;',
      '  end;', 'const', '  CMax = 3;', '  CTab: array[0..1] of record D1: Integer; D2: string; end = ((D1: 1; D2: ''a''), (D1: CMax; D2: ''b''));',
      '  CNest: array[TE] of array[0..CMax] of record E1: Integer; E2: record E3: Integer; end; end = (((E1: 1; E2: (E3: 2))), ((E1: 3; E2: (E3: 4))));',
      '  CPlain: record P1: Integer; end = (P1: 9);', 'var', '  A1, Y, G1: Integer;', '  VArr: TCellArr;', '  VN: TNest;',
      '  VDyn: array of record F1: Integer; F2: array of record F3: TE; end; end;', 'implementation', 'procedure TC.Go;', 'begin', '  Y := 1;', '  FArr[0].Y := 2;',
      'end;', 'procedure Go;', 'const LTab: array[0..1] of record H1: Integer; end = ((H1: 1), (H1: 2));', 'var LV: array of record I1: Integer; end;', 'begin',
      '  A1 := 1;', '  VArr[eA].A1 := 2;', '  VN[0, 1][2].C1 := 3;', '  G1 := CTab[0].D1;', '  G1 := CNest[eA][0].E2.E3;', '  G1 := LTab[1].H1;',
      '  VDyn[0].F2[1].F3 := eA;', '  LV[0].I1 := 4;', '  with VDyn[1] do F1 := 5;', '  var IV: array[0..CMax] of record J1: Integer; end;', '  IV[0].J1 := 6;',
      '  G1 := uTab.CTab[1].D1;', '  for var R in CTab do G1 := 1;', '  with CTab[1] do G1 := D1;', '  with VArr[eB] do G1 := A1;', 'end;', 'end.']));
  AFx.Put('src\Exp.dpr', Lines([
      'library Exp;', 'const NM = ''x'';', 'procedure Log(A: Integer); overload;', 'begin', 'end;', 'procedure Log(const A: string; B: Integer = 2); overload;', 'begin',
      'end;', 'procedure Log(var A: string); overload;', 'begin', 'end;', 'procedure Alone(P: Pointer);', 'begin', 'end;', 'exports', '  Log(A: Integer) name ''LogI'',',
      '  Log(const Other: string { ) };', '    B: Integer = 2) name ''LogS'',', '  Log(var A: string) name NM,', '  Alone(Q: Pointer) name ''Alone'',',
      '  Log name ''First'';', 'begin', 'end.']));
end;

{ The rows of a query, without the line that tells the time. }
function RowsOf(AFx: TC4Fx; const ASql: string): string;
begin
  Result:= '';
  for var Line: string in AFx.Run(['sql', '--db', AFx.P('t.sqlite'), '--limit', '0', '--query', ASql]).Out.Split([#10]) do
    if Line.StartsWith('[') then Result:= Result + Line.Trim + #10;
end;

{ True when no line of ARows stands there twice. }
function NoneTwice(const ARows: string): Boolean;
begin
  Result:= ARows <> '';
  var Last: string:= '';
  for var Line: string in ARows.Split([#10], TStringSplitOptions.ExcludeEmpty) do
  begin
    if Line = Last then Exit(False);
    Last:= Line;
  end;
end;

procedure TDLTV320indexGapsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v320index');
  try
    WriteFiles(Fx);
    var Index: TArray<string>:= ['index', Fx.P('src'), '--db', Fx.P('t.sqlite'), '--library-db', 'none'];
    var Said: string:= Fx.Run(Index).Out;
    var Symbols: string:= RowsOf(Fx, SQL_SYMBOLS);
    var Refs   : string:= RowsOf(Fx, SQL_REFS);
    CheckRows(CT_SYMBOLS, Symbols);
    CheckRows(CT_REFS, Refs);
    CheckRows(CT_EXPORTS, RowsOf(Fx, SQL_EXPORTS));
    FRec.Add('no-parse-error', Said.Contains('parse-errors=0'), Copy(Said, 1, SHOWN_OUT));
    FRec.Add('each-place-once', NoneTwice(Refs), Copy(Refs, 1, SHOWN_OUT));
    Fx.Put('src\uTab.pas', Fx.Text('src\uTab.pas') + Lines(['{ changed }']));
    Fx.Run(Index);
    var Later: string:= RowsOf(Fx, SQL_SYMBOLS);
    FRec.Add('later-run-same-symbols', (Later <> '') and (Later = Symbols), Copy(Later, 1, SHOWN_OUT));
    Later:= RowsOf(Fx, SQL_REFS);
    FRec.Add('later-run-same-links', (Later <> '') and (Later = Refs), Copy(Later, 1, SHOWN_OUT));
  finally
    Fx.Free;
  end;
end;

procedure TDLTV320indexGapsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV320indexGapsTest.V320indexGapsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V320indexGapsCheck', IdsOf(CT_SYMBOLS) + IdsOf(CT_REFS) + IdsOf(CT_EXPORTS) + CT_MORE);
  TDUnitX.RegisterTestFixture(TDLTV320indexGapsTest);

end.
