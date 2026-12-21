unit DLT.V220r22d.ListElement;

/// <summary>2.2 lane R22D: a member called on a bare inherited parameterless function of a LIBRARY generic
/// ancestor -- `First.Amount`, `Last.Amount` inside a method of `class(TObjectList&lt;TOrder&gt;)` -- binds the
/// element class's member, as `Self.First.Amount` already did.</summary>
/// <remarks>One fixture project is written to a scratch folder, indexed with the platform library (read only) and
/// asked, per probe member name, for its call edge target. Controls: forms that resolved before this lane
/// (`Items[I]`, `Self.First`, `for var P in Self`, an IList&lt;T&gt; field subscript, `for var P in L` on a
/// TList&lt;T&gt; local) must still resolve, and a nearer declaration of the name -- an own `First` method, a local
/// named `First` -- must keep its own type. Category v220r22d.</remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework;

type
  /// <summary>Raised by the fixture setup when the fixture cannot be indexed.</summary>
  ER22DSetup = class(Exception);

  /// <summary>Generic list element members reached through inherited list members.</summary>
  [TestFixture]
  [Category('v220r22d')]
  TDLV220R22DListElement = class
  strict private
    FWork, FDb, FSetupError: string;
    function Probe(const pName: string): string;
  public
    /// <summary>Writes and indexes the fixture project.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A member of a generic list element binds the project method, certain.</summary>
    /// <param name="pName">The element member called.</param>
    /// <param name="pTarget">Its expected project target.</param>
    [Test]
    [TestCase('bare First in a list method', 'B01,R22Cases.TOrder.B01')]
    [TestCase('bare Last in a list method', 'B02,R22Cases.TOrder.B02')]
    [TestCase('bare First in a grandchild list class', 'B03,R22Cases.TOrder.B03')]
    [TestCase('bare Last in a nested routine of a list method', 'B04,R22Cases.TOrder.B04')]
    [TestCase('control: bare Items[I]', 'B05,R22Cases.TOrder.B05')]
    [TestCase('control: Self.First', 'B06,R22Cases.TOrder.B06')]
    [TestCase('control: for var P in Self', 'B07,R22Cases.TOrder.B07')]
    [TestCase('control: IList field subscript', 'B08,R22Cases.TOrder.B08')]
    [TestCase('control: for var P in a TList local', 'B09,R22Cases.TOrder.B09')]
    [TestCase('own First method shadows the ancestor', 'Z01,R22Cases.TOther.Z01')]
    [TestCase('local named First shadows the ancestor', 'Z02,R22Cases.TOther.Z02')]
    procedure ListElementMemberBinds(const pName, pTarget: string);
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.Paths;

const
  PROG = 'R22Fx';
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-21 v220 R22D: the platform library DB lives at this fixed machine path; read only
  MS_PER_MIN = 60000;
  STEP_TIMEOUT_MS = 5 * MS_PER_MIN;
  MSG_LEN = 900;
  DPR =
    'program R22Fx;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  System.SysUtils,'#10'  R22Cases in ''R22Cases.pas'';'#10 +
    'begin'#10'  RunAll;'#10'end.'#10;
  CASES =
    'unit R22Cases;'#10'interface'#10'uses'#10'  System.Generics.Collections, Spring.Collections;'#10 +
    'type'#10 +
    '  TOther = class'#10'  public'#10'    function Z01: Double;'#10'    function Z02: Double;'#10'  end;'#10 +
    '  TOrder = class'#10'  public'#10 +
    '    function B01: Double;'#10'    function B02: Double;'#10'    function B03: Double;'#10 +
    '    function B04: Double;'#10'    function B05: Double;'#10'    function B06: Double;'#10 +
    '    function B07: Double;'#10'    function B08: Double;'#10'    function B09: Double;'#10 +
    '    function Z01: Double;'#10'    function Z02: Double;'#10'  end;'#10 +
    '  TOrderList = class(TObjectList<TOrder>)'#10'  private'#10'    FIList: IList<TOrder>;'#10'  public'#10 +
    '    function Total: Double;'#10'    function Local: Double;'#10'  end;'#10 +
    '  TOrderList2 = class(TOrderList)'#10'  public'#10'    function Total2: Double;'#10'  end;'#10 +
    '  TShadowList = class(TObjectList<TOrder>)'#10'  public'#10 +
    '    function First: TOther;'#10'    function Total3: Double;'#10'  end;'#10 +
    'procedure RunAll;'#10 +
    'implementation'#10 +
    'function TOther.Z01: Double;'#10'begin'#10'  Result := 1;'#10'end;'#10 +
    'function TOther.Z02: Double;'#10'begin'#10'  Result := 1;'#10'end;'#10 +
    'function TOrder.B01: Double;'#10'begin'#10'  Result := 1;'#10'end;'#10 +
    'function TOrder.B02: Double;'#10'begin'#10'  Result := 1;'#10'end;'#10 +
    'function TOrder.B03: Double;'#10'begin'#10'  Result := 1;'#10'end;'#10 +
    'function TOrder.B04: Double;'#10'begin'#10'  Result := 1;'#10'end;'#10 +
    'function TOrder.B05: Double;'#10'begin'#10'  Result := 1;'#10'end;'#10 +
    'function TOrder.B06: Double;'#10'begin'#10'  Result := 1;'#10'end;'#10 +
    'function TOrder.B07: Double;'#10'begin'#10'  Result := 1;'#10'end;'#10 +
    'function TOrder.B08: Double;'#10'begin'#10'  Result := 1;'#10'end;'#10 +
    'function TOrder.B09: Double;'#10'begin'#10'  Result := 1;'#10'end;'#10 +
    'function TOrder.Z01: Double;'#10'begin'#10'  Result := 1;'#10'end;'#10 +
    'function TOrder.Z02: Double;'#10'begin'#10'  Result := 1;'#10'end;'#10 +
    'function TOrderList.Total: Double;'#10'var'#10'  I: Integer;'#10 +
    '  function Tail: Double;'#10'  begin'#10'    Result := Last.B04;'#10'  end;'#10 +
    'begin'#10'  Result := First.B01 + Last.B02 + Tail;'#10 +
    '  for I := 0 to Count - 1 do'#10'    Result := Result + Items[I].B05;'#10 +
    '  Result := Result + Self.First.B06 + FIList[0].B08;'#10 +
    '  for var P in Self do'#10'    Result := Result + P.B07;'#10'end;'#10 +
    'function TOrderList.Local: Double;'#10'var'#10'  First: TOther;'#10'begin'#10 +
    '  First := TOther.Create;'#10'  Result := First.Z02;'#10'end;'#10 +
    'function TOrderList2.Total2: Double;'#10'begin'#10'  Result := First.B03;'#10'end;'#10 +
    'function TShadowList.First: TOther;'#10'begin'#10'  Result := nil;'#10'end;'#10 +
    'function TShadowList.Total3: Double;'#10'begin'#10'  Result := First.Z01;'#10'end;'#10 +
    'procedure RunAll;'#10'var'#10'  L: TList<TOrder>;'#10'  X: Double;'#10'begin'#10 +
    '  L := TList<TOrder>.Create;'#10'  X := 0;'#10 +
    '  for var P in L do'#10'    X := X + P.B09;'#10'  if X > 0 then'#10'    Exit;'#10 +
    'end;'#10'end.'#10;

function Engine(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, '', STEP_TIMEOUT_MS);
end;

procedure TDLV220R22DListElement.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v220r22d');
  try
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, PROG + '.dpr'), DPR);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'R22Cases.pas'), CASES);
    FDb:= TPath.Combine(FWork, 'r22.sqlite');
    var Ix: TDLProcResult:= Engine(['index', '--project', TPath.Combine(FWork, PROG + '.dpr'), '--db', FDb,
      '--library-db', LIBRARY_DB]);
    if not TFile.Exists(FDb) then
      raise ER22DSetup.Create('index made no db: ' + Copy(Ix.Both, 1, MSG_LEN));
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-21 v220 R22D: not swallowed: FSetupError keeps the message and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV220R22DListElement.TearDownFixture;
begin
  if FWork <> '' then
    TDLWorkDir.Drop(FWork);
end;

{ '<confidence>|<qualified name of the call edge target>' of the call named pName; the resolved row wins when the
  name has several refs (MAX: '|' sorts before any text) }
function TDLV220R22DListElement.Probe(const pName: string): string;
begin
  var Sql: string:= 'SELECT MAX(COALESCE(e.confidence, '''') || ''|'' || COALESCE(s.qualified_name, '''')) ' +
    'FROM refs r LEFT JOIN call_edges e ON e.ref_id = r.id LEFT JOIN symbols s ON s.id = e.target_symbol_id ' +
    'WHERE r.name_text = ''' + pName + ''' AND r.kind IN (''call'', ''member-access'')';
  var Run: TDLProcResult:= Engine(['sql', '--query', Sql, '--db', FDb, '--json']);
  var M: TMatch:= TRegEx.Match(Run.StdOut, '"rows"\s*:\s*\[\s*\[\s*"([^"]*)"');
  if not M.Success then
    raise ER22DSetup.Create('sql gave no row for ' + pName + ': ' + Copy(Run.Both, 1, MSG_LEN));
  Result:= M.Groups[1].Value;
end;

procedure TDLV220R22DListElement.ListElementMemberBinds(const pName, pTarget: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('certain|' + pTarget, Probe(pName), pName);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220R22DListElement);

end.