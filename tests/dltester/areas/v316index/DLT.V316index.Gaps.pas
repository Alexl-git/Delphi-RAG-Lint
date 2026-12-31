unit DLT.V316index.Gaps;

/// <summary>2.16 INDEX316: var sections in a class, exports with parameters, assembler without a semicolon, class constructors, the main
/// block of a program, a with over a library variable, property types from the library, includes that begin with a bare declaration.</summary>
/// <remarks>Category v316index. A small library is written and indexed first, then one project over it.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One project index with a file per case; every check reads one row of it.</summary>
  [TestFixture]
  [Category('v316index')]
  TDLTV316indexGapsTest = class
  strict private
    FRec: TC4Rec;
    procedure CheckRows(const ARows: TArray<string>; const AAnswer: string);
    class procedure WriteLibrary(AFx: TC4Fx); static;
    class procedure WriteForms(AFx: TC4Fx); static;
    class procedure WriteLinks(AFx: TC4Fx); static;
    class procedure WriteIncludes(AFx: TC4Fx); static;
    procedure CheckReports(AFx: TC4Fx);
    procedure CheckLaterRun(AFx: TC4Fx; const ASymbols, ARefs: string);
  public
    /// <summary>Writes and indexes the files and records all checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V316indexGapsCheck(const pId: string);
  end;

implementation

uses
  System.Hash,
  System.SysUtils;

const
  SHOWN_OUT = 7000;  { characters of the tool output in a failure message }
  ABSENT    = '!';   { before a text that must not be there }

  SQL_SYMBOLS = 'SELECT ''['' || s.kind || '' '' || s.qualified_name || '' '' || COALESCE(s.modifiers, '''') || ''|'' || COALESCE(s.signature, '''') || ''|'' || COALESCE(s.impl_start_line, 0) || '']'' AS r ' +
    'FROM symbols s ORDER BY 1';
  SQL_REFS    = 'SELECT ''['' || replace(f.path, rtrim(f.path, replace(f.path, ''\'', '''')), '''') || '':'' || r.start_line || '':'' || r.start_col || '' '' || r.kind || '' '' || r.name_text || ''='' || ' +
    'COALESCE(s.qualified_name, r.external_target, ''-'') || '']'' AS r FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = r.symbol_id ORDER BY 1';

  { kind, name, visibility, type and first line of the body }
  CT_SYMBOLS: TArray<string> = [
    'var-section-field=[field uVars.TA.FOne private|Integer|0]',
    'var-section-second-name=[field uVars.TA.FThree private|string|0]',
    'var-section-strict=[field uVars.TA.FFour strict private|Boolean|0]',
    'var-section-record=[field uVars.TR.X public|Integer|0]',
    'class-var-stays-a-variable=[var uVars.TA.FShared public|Integer|0]',
    'unit-variable-stays-a-variable=[var uVars.GOne |Integer|0]',
    'assembler-without-semicolon=[function uAsm.A2 |: Integer|13]',
    'assembler-control=[function uAsm.A1 |: Integer|8]',
    'routine-behind-assembler=[procedure uAsm.After ||18]',
    'property-type-of-the-library=[property uProps.TLeaf.Sorted published|:  Boolean|0]',
    'property-type-the-unit-cannot-name=[property uProps.TLeaf.Shade published|:  TLibShade|0]',
    'property-type-of-the-project=[property uProps.TLeaf.Size published|: Integer|0]',
    'include-behind-type=[class uHost.TInc ||0]',
    'include-behind-type-member=[field uHost.TInc.FA private|Integer|0]',
    'include-behind-const=[const uHost.C_ONE |Integer = 1|0]',
    'include-behind-var=[var uHost.GInc |Integer|0]',
    'include-with-its-own-word=[class uHost.THeaded ||0]',
    'include-in-a-routine-is-no-unit-constant=!uHost.C_LOCAL'];

  { file, line, column, kind and name of a reference, and what it is linked to }
  CT_REFS: TArray<string> = [
    'exports-with-parameters=[Exp.dpr:16:3 export Leak=Exp.Leak]',
    'exports-with-two-parameters=[Exp.dpr:17:3 export Leak2=Exp.Leak2]',
    'exports-control=[Exp.dpr:18:3 export Plain=Exp.Plain]',
    'exports-names-no-type=!export Pointer',
    'var-section-write=[uVars.pas:25:3 write FOne=uVars.TA.FOne]',
    'class-constructor-alone=[uCtor.pas:27:14 member-access Create=System.TObject.Create]',
    'class-destructor-alone=[uCtor.pas:28:5 member-access Destroy=System.TObject.Destroy]',
    'class-constructor-of-a-library-class=[uCtor.pas:29:13 call Create=LibBase.TLib.Create]',
    'class-constructor-below-a-library-class=[uCtor.pas:30:15 call Create=LibBase.TLib.Create]',
    'main-block-event=[App.dpr:26:5 member-access OnNote=LibBase.TLib.OnNote]',
    'main-block-property=[App.dpr:27:5 member-access Sorted=LibBase.TLib.Sorted]',
    'main-block-call=[App.dpr:28:5 call Add=LibBase.TLib.Add]',
    'main-block-project-type=[App.dpr:25:12 member-access Noted=App.THook.Noted]',
    'main-block-with-library-variable=[App.dpr:30:5 write OnNote=LibBase.TLib.OnNote]',
    'main-block-with-handler=[App.dpr:30:17 member-access Noted=App.THook.Noted]',
    'routine-with-library-variable=[App.dpr:19:5 write OnNote=LibBase.TLib.OnNote]',
    'initialization-property=[uCtor.pas:34:5 member-access Sorted=LibBase.TLib.Sorted]',
    'include-type-is-used=[uHost.pas:14:8 type_use TInc=uHost.TInc]',
    'include-constant-is-used=[uHost.pas:31:8 read C_ONE=uHost.C_ONE]',
    'include-position-in-its-file=[typepart.inc:3:9 type_use Integer=-]'];

  CT_OUTPUT: TArray<string> = [
    'no-parse-error=parse-errors=0'];

  CT_LATER: TArray<string> = ['proptree-writes-nothing', 'proptree-type-of-the-library', 'later-run-same-symbols', 'later-run-same-links',
    'other-ancestor-no-type'];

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
procedure TDLTV316indexGapsTest.CheckRows(const ARows: TArray<string>; const AAnswer: string);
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

class procedure TDLTV316indexGapsTest.WriteLibrary(AFx: TC4Fx);
begin
  AFx.Put('lib\System.pas', Lines(['unit System;', 'interface', 'type', '  TObject = class', '    constructor Create;', '    procedure Free;', '    destructor Destroy; virtual;', '  end;',
    'implementation', 'constructor TObject.Create;', 'begin', 'end;', 'procedure TObject.Free;', 'begin', 'end;', 'destructor TObject.Destroy;', 'begin', 'end;', 'end.']));
  AFx.Put('lib\LibShades.pas', Lines(['unit LibShades;', 'interface', 'type', '  TLibShade = (lsDark, lsLight);', 'implementation', 'end.']));
  AFx.Put('lib\LibBase.pas', Lines(['unit LibBase;', 'interface', 'uses', '  LibShades;', 'type', '  TNote = procedure(Sender: TObject) of object;', '  TLib = class', '  private',
    '    FSorted: Boolean;', '    FShade: TLibShade;', '    FNote: TNote;', '  protected', '    class constructor Create;', '    property Shade: TLibShade read FShade write FShade;', '  public',
    '    constructor Create(ASize: Integer);', '    procedure Add(const AText: string);', '    property Sorted: Boolean read FSorted write FSorted;', '    property OnNote: TNote read FNote write FNote;', '  end;',
    'var', '  LibApp: TLib;', 'implementation', 'class constructor TLib.Create;', 'begin', 'end;', 'constructor TLib.Create(ASize: Integer);', 'begin', 'end;',
    'procedure TLib.Add(const AText: string);', 'begin', 'end;', 'end.']));
end;

class procedure TDLTV316indexGapsTest.WriteForms(AFx: TC4Fx);
begin
  AFx.Put('app\uVars.pas', Lines(['unit uVars;', 'interface', 'type', '  TA = class', '  private var', '    FOne: Integer;', '    FTwo, FThree: string;', '  public', '    class var FShared: Integer;',
    '    procedure Go;', '  strict private', '    var FFour: Boolean;', '  end;', '  TR = record', '  public var', '    X: Integer;', '  end;', 'var', '  GOne: Integer;', 'implementation',
    'procedure TA.Go;', 'var', '  L: Integer;', 'begin', '  FOne := 1;', '  L := FOne;', 'end;', 'end.']));
  AFx.Put('app\uAsm.pas', Lines(['unit uAsm;', 'interface', 'function A1: Integer;', 'function A2: Integer;', 'procedure After;', 'implementation', '', 'function A1: Integer; assembler;', 'asm', '  mov eax, 1', 'end;', '',
    'function A2: Integer; assembler', 'asm', '  mov eax, 2', 'end;', '', 'procedure After;', 'begin', 'end;', 'end.']));
  AFx.Put('app\Exp.dpr', Lines(['library Exp;', '', 'procedure Leak(P: Pointer); stdcall;', 'begin', 'end;', '', 'function Leak2(P: Pointer; const S: string): Integer; stdcall;', 'begin', 'end;', '',
    'procedure Plain;', 'begin', 'end;', '', 'exports', '  Leak(P: Pointer) name ''LeakA'',', '  Leak2(P: Pointer; const S: string) name ''LeakB'' resident,', '  Plain index 3 name ''PlainC'';', '', 'begin', 'end.']));
end;

class procedure TDLTV316indexGapsTest.WriteLinks(AFx: TC4Fx);
begin
  AFx.Put('app\App.dpr', Lines(['program App;', 'uses', '  LibBase,', '  uVars in ''uVars.pas'',', '  uAsm in ''uAsm.pas'',', '  uCtor in ''uCtor.pas'',', '  uBase in ''uBase.pas'', uProps in ''uProps.pas'',', '  uHost in ''uHost.pas'';',
    'type', '  THook = class', '    procedure Noted(Sender: TObject);', '  end;', 'procedure THook.Noted(Sender: TObject);', 'begin', 'end;', 'var L: TLib; H: THook; N: TNote;',
    'procedure InRoutine;', 'begin with LibApp do', '    OnNote := H.Noted;', 'end;', 'begin', '  H := THook.Create;', '  L := TLib.Create(1);', '',
    '  N :=   H.Noted;', '  L.OnNote := N;', '  L.Sorted := True;', '  L.Add(''x'');', '  with LibApp do', '    OnNote := H.Noted;', 'end.']));
  AFx.Put('app\uCtor.pas', Lines(['unit uCtor;', 'interface', 'uses', '  LibBase;', 'type', '  TOnly = class', '    class constructor Create;', '    class destructor Destroy;', '  end;', '  TBelow = class(TLib)',
    '    class constructor Create;', '  end;', 'implementation', 'class constructor TOnly.Create;', 'begin', 'end;', 'class destructor TOnly.Destroy;', 'begin', 'end;', 'class constructor TBelow.Create;', 'begin', 'end;',
    'procedure Use;', 'var', '  O: TOnly; B, C: TLib;', 'begin', '  O := TOnly.Create;', '  O.Destroy;', '  B := TLib.Create(1);', '  C := TBelow.Create(1);', 'end;', 'var G: TLib;', 'initialization', '  G.Sorted := True;', 'end.']));
  AFx.Put('app\uBase.pas', Lines(['unit uBase;', 'interface', 'uses', '  LibBase;', 'type', '  TBase = class(TLib)', '  private', '    FSize: Integer;', '  protected', '    property Size: Integer read FSize write FSize;', '  end;', 'implementation', 'end.']));
  AFx.Put('app\uProps.pas', Lines(['unit uProps;', 'interface', 'uses', '  LibBase, uBase;', 'type', '  TLeaf = class(TBase)', '  published', '    property Size;', '    property Sorted;', '    property Shade;', '  end;', 'implementation', 'end.']));
end;

{ constpart.inc, typepart.inc and varpart.inc begin with a declaration whose section word stands in the host. }
class procedure TDLTV316indexGapsTest.WriteIncludes(AFx: TC4Fx);
begin
  AFx.Put('app\uHost.pas', Lines(['unit uHost;', 'interface', 'const', '  {$I constpart.inc}', 'type', '  {$I typepart.inc}', '{$I headed.inc}', 'var', '  {$I varpart.inc}', '', 'type', '  THost = class', '  public',
    '    H: TInc;', '    procedure Go;', '  end;', '', 'procedure Local;', '', 'implementation', '', 'procedure Local;', 'const', '  {$I localpart.inc}', 'begin', 'end;', '',
    'procedure THost.Go;', 'begin', '  GInc :=', '       C_ONE;', 'end;', '', 'end.']));
  AFx.Put('app\constpart.inc', Lines(['  C_ONE = 1;', '  C_TWO = ''two'';']));
  AFx.Put('app\typepart.inc', Lines(['  TInc = class', '  private', '    FA: Integer;', '  end;']));
  AFx.Put('app\headed.inc', Lines(['type', '  THeaded = class', '  end;']));
  AFx.Put('app\varpart.inc', Lines(['  GInc: Integer;']));
  AFx.Put('app\localpart.inc', Lines(['  C_LOCAL = 1;']));
end;

{ The rows of a query, without the line that tells the time. }
function RowsOf(AFx: TC4Fx; const ADb, ASql: string): string;
begin
  Result:= '';
  for var Line: string in AFx.Run(['sql', '--db', AFx.P(ADb), '--limit', '0', '--query', ASql]).Out.Split([#10]) do
    if Line.StartsWith('[') then Result:= Result + Line.Trim + #10;
end;

{ A report reads the types; it does not write one. }
procedure TDLTV316indexGapsTest.CheckReports(AFx: TC4Fx);
begin
  var Before: string:= THashSHA2.GetHashStringFromFile(AFx.P('app.sqlite'));
  var Tree: string:= AFx.Run(['proptree', '--qname', 'uProps.TLeaf', '--db', AFx.P('app.sqlite')]).Out;
  FRec.Add('proptree-writes-nothing', Before = THashSHA2.GetHashStringFromFile(AFx.P('app.sqlite')), Tree);
  FRec.Add('proptree-type-of-the-library', Tree.Contains('Shade: TLibShade') and Tree.Contains('Sorted: Boolean'), Tree);
end;

{ A run after a change of one file gives the rows of a first run; another ancestor in another file takes the type away. }
procedure TDLTV316indexGapsTest.CheckLaterRun(AFx: TC4Fx; const ASymbols, ARefs: string);
begin
  var Index: TArray<string>:= ['index', '--project', AFx.P('app\App.dpr'), '--db', AFx.P('app.sqlite'), '--library-db', AFx.P('library-t.sqlite')];
  AFx.Put('app\uBase.pas', AFx.Text('app\uBase.pas') + Lines(['{ changed }']));
  AFx.Run(Index);
  var Later: string:= RowsOf(AFx, 'app.sqlite', SQL_SYMBOLS);
  FRec.Add('later-run-same-symbols', (Later <> '') and (Later = ASymbols), Copy(Later, 1, SHOWN_OUT));
  Later:= RowsOf(AFx, 'app.sqlite', SQL_REFS);
  FRec.Add('later-run-same-links', (Later <> '') and (Later = ARefs), Copy(Later, 1, SHOWN_OUT));
  AFx.Put('app\uBase.pas', AFx.Text('app\uBase.pas').Replace('class(TLib)', 'class'));
  AFx.Run(Index);
  Later:= RowsOf(AFx, 'app.sqlite', SQL_SYMBOLS);
  FRec.Add('other-ancestor-no-type', Later.Contains('[property uProps.TLeaf.Shade published||0]') and Later.Contains('[property uProps.TLeaf.Size published|: Integer|0]'), Copy(Later, 1, SHOWN_OUT));
end;
procedure TDLTV316indexGapsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v316index');
  try
    WriteLibrary(Fx);
    WriteForms(Fx);
    WriteLinks(Fx);
    WriteIncludes(Fx);
    Fx.Run(['index', Fx.P('lib'), '--db', Fx.P('library-t.sqlite'), '--library-db', 'none']);
    var Said: string:= Fx.Run(['index', '--project', Fx.P('app\App.dpr'), '--db', Fx.P('app.sqlite'), '--library-db', Fx.P('library-t.sqlite')]).Out;
    var Symbols: string:= RowsOf(Fx, 'app.sqlite', SQL_SYMBOLS);
    var Refs   : string:= RowsOf(Fx, 'app.sqlite', SQL_REFS);
    var Alone  : string:= Fx.Run(['index', '--project', Fx.P('app\Exp.dpr'), '--db', Fx.P('exp.sqlite'), '--library-db', 'none']).Out;
    CheckRows(CT_SYMBOLS, Symbols);
    CheckRows(CT_REFS, Refs + RowsOf(Fx, 'exp.sqlite', SQL_REFS));
    FRec.Add('no-parse-error', Said.Contains('parse-errors=0') and Alone.Contains('parse-errors=0'), Copy(Said, 1, SHOWN_OUT));
    CheckReports(Fx);
    CheckLaterRun(Fx, Symbols, Refs);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV316indexGapsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV316indexGapsTest.V316indexGapsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V316indexGapsCheck', IdsOf(CT_SYMBOLS) + IdsOf(CT_REFS) + IdsOf(CT_OUTPUT) + CT_LATER);
  TDUnitX.RegisterTestFixture(TDLTV316indexGapsTest);

end.