unit DLT.V220x8.GenericMembers;

/// <summary>2.2 lane X8: a member access reached through an instantiated generic type binds once the type
/// arguments are substituted -- the default indexer, Items[], First / Last, Values, a for-in element and a TPair
/// field of RTL and Spring4D collections, a project generic's T-typed result, a generic method called with explicit
/// type arguments (`M.Make&lt;TOrder&gt;.X`, `GlobalContainer.RegisterType&lt;T&gt;.Implements&lt;I&gt;.AsSingleton`)
/// and a typecast to a generic instance (`TList&lt;TOrder&gt;(X).First.X`).</summary>
/// <remarks>One fixture project is written to a scratch folder, indexed with the platform library (read only) and
/// asked, per probe member name, for its stored external target and call edge. Every probe name is declared once.
/// Controls: a plain typed call and forms that resolved before this lane must still resolve; a member the element
/// type does not declare must stay unbound. Category v220x8.</remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework;

type
  /// <summary>Raised by the fixture setup when the fixture cannot be indexed.</summary>
  EX8Setup = class(Exception);

  /// <summary>Member accesses through instantiated generic types.</summary>
  [TestFixture]
  [Category('v220x8')]
  TDLV220X8GenericMembers = class
  strict private
    FWork, FDb, FSetupError: string;
    function Probe(const pName: string): string;
  public
    /// <summary>Writes and indexes the fixture project.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A member of an element reached through a generic instance binds the project method of the
    /// substituted type argument.</summary>
    /// <param name="pName">The element member called (declared once, on X8Cases.TOrder).</param>
    [Test]
    [TestCase('control: plain typed var', 'Plain')]
    [TestCase('TList default indexer', 'ListIndex')]
    [TestCase('TList.First', 'ListFirst')]
    [TestCase('TList.Last', 'ListLast')]
    [TestCase('for-in over TList', 'ListForIn')]
    [TestCase('TObjectList default indexer', 'ObjListIndex')]
    [TestCase('TDictionary default indexer', 'DictIndex')]
    [TestCase('TDictionary.Items[]', 'DictItems')]
    [TestCase('for-in over TDictionary.Values', 'DictValues')]
    [TestCase('Spring TPair.Value of a for-in over Spring IDictionary', 'PairValue')]
    [TestCase('TObjectDictionary default indexer', 'ObjDictIndex')]
    [TestCase('Spring IList default indexer', 'IListIndex')]
    [TestCase('Spring IList.First', 'IListFirst')]
    [TestCase('Spring IList.Last', 'IListLast')]
    [TestCase('for-in over Spring IList', 'IListForIn')]
    [TestCase('Spring IDictionary default indexer', 'IDictIndex')]
    [TestCase('for-in over Spring IDictionary.Values', 'IDictValues')]
    [TestCase('project generic function result T', 'BoxGet')]
    [TestCase('project generic property T', 'BoxItem')]
    [TestCase('generic method type argument as result', 'MakeOne')]
    [TestCase('generic method returning TList of its argument', 'MakeListFirst')]
    [TestCase('typecast to a generic instance', 'CastFirst')]
    [TestCase('typecast to a generic instance, indexed', 'CastIndex')]
    procedure ElementMemberBinds(const pName: string);
    /// <summary>A Spring4D fluent registration chain with explicit method type arguments binds the library member.</summary>
    /// <param name="pName">The last member of the chain.</param>
    /// <param name="pTarget">Its expected external target.</param>
    [Test]
    [TestCase('RegisterType<T>.AsSingleton', 'AsSingleton,Spring.Container.Registration.TRegistration.AsSingleton')]
    [TestCase('RegisterType<T>.Implements<I>.AsSingletonPerThread',
      'AsSingletonPerThread,Spring.Container.Registration.TRegistration.AsSingletonPerThread')]
    procedure FluentChainBinds(const pName, pTarget: string);
    /// <summary>Negative control: a member the substituted element type does not declare stays unbound.</summary>
    [Test] procedure UndeclaredElementMemberStaysUnbound;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.Paths;

const
  PROG = 'X8Fx';
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-21 v220 X8: the platform library DB lives at this fixed machine path; read only
  MS_PER_MIN = 60000;
  STEP_TIMEOUT_MS = 5 * MS_PER_MIN;
  MSG_LEN = 900;
  NO_TARGET = '|';
  OWNER = 'X8Cases.TOrder.';
  DPR =
    'program X8Fx;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  System.SysUtils,'#10'  X8Cases in ''X8Cases.pas'';'#10 +
    'begin'#10'  RunAll;'#10'end.'#10;
  CASES =
    'unit X8Cases;'#10'interface'#10'uses'#10 +
    '  System.SysUtils, System.Classes, System.Generics.Collections, Spring.Collections, Spring.Container;'#10 +
    'type'#10 +
    '  IOrder = interface'#10'    [''{0D5E3B9A-7A51-4C55-9C0B-3B8D1B6C2A11}'']'#10'  end;'#10 +
    '  TOrder = class(TInterfacedObject, IOrder)'#10'  public'#10 +
    '    procedure Plain;'#10'    procedure ListIndex;'#10'    procedure ListFirst;'#10'    procedure ListLast;'#10 +
    '    procedure ListForIn;'#10'    procedure ObjListIndex;'#10'    procedure DictIndex;'#10 +
    '    procedure DictItems;'#10'    procedure DictValues;'#10'    procedure PairValue;'#10 +
    '    procedure ObjDictIndex;'#10'    procedure IListIndex;'#10'    procedure IListFirst;'#10 +
    '    procedure IListLast;'#10'    procedure IListForIn;'#10'    procedure IDictIndex;'#10 +
    '    procedure IDictValues;'#10'    procedure BoxGet;'#10'    procedure BoxItem;'#10'    procedure MakeOne;'#10 +
    '    procedure MakeListFirst;'#10'    procedure CastFirst;'#10'    procedure CastIndex;'#10'  end;'#10 +
    '  TBox<T: class> = class'#10'  private'#10'    FItem: T;'#10'  public'#10 +
    '    function Get: T;'#10'    property Item: T read FItem;'#10'  end;'#10 +
    '  TMaker = class'#10'  public'#10 +
    '    function Make<T: class, constructor>: T;'#10'    function MakeList<T>: TList<T>;'#10'  end;'#10 +
    'procedure RunAll;'#10 +
    'implementation'#10 +
    'procedure TOrder.Plain;'#10'begin'#10'end;'#10 +
    'procedure TOrder.ListIndex;'#10'begin'#10'end;'#10 +
    'procedure TOrder.ListFirst;'#10'begin'#10'end;'#10 +
    'procedure TOrder.ListLast;'#10'begin'#10'end;'#10 +
    'procedure TOrder.ListForIn;'#10'begin'#10'end;'#10 +
    'procedure TOrder.ObjListIndex;'#10'begin'#10'end;'#10 +
    'procedure TOrder.DictIndex;'#10'begin'#10'end;'#10 +
    'procedure TOrder.DictItems;'#10'begin'#10'end;'#10 +
    'procedure TOrder.DictValues;'#10'begin'#10'end;'#10 +
    'procedure TOrder.PairValue;'#10'begin'#10'end;'#10 +
    'procedure TOrder.ObjDictIndex;'#10'begin'#10'end;'#10 +
    'procedure TOrder.IListIndex;'#10'begin'#10'end;'#10 +
    'procedure TOrder.IListFirst;'#10'begin'#10'end;'#10 +
    'procedure TOrder.IListLast;'#10'begin'#10'end;'#10 +
    'procedure TOrder.IListForIn;'#10'begin'#10'end;'#10 +
    'procedure TOrder.IDictIndex;'#10'begin'#10'end;'#10 +
    'procedure TOrder.IDictValues;'#10'begin'#10'end;'#10 +
    'procedure TOrder.BoxGet;'#10'begin'#10'end;'#10 +
    'procedure TOrder.BoxItem;'#10'begin'#10'end;'#10 +
    'procedure TOrder.MakeOne;'#10'begin'#10'end;'#10 +
    'procedure TOrder.MakeListFirst;'#10'begin'#10'end;'#10 +
    'procedure TOrder.CastFirst;'#10'begin'#10'end;'#10 +
    'procedure TOrder.CastIndex;'#10'begin'#10'end;'#10 +
    'function TBox<T>.Get: T;'#10'begin'#10'  Result := FItem;'#10'end;'#10 +
    'function TMaker.Make<T>: T;'#10'begin'#10'  Result := T.Create;'#10'end;'#10 +
    'function TMaker.MakeList<T>: TList<T>;'#10'begin'#10'  Result := TList<T>.Create;'#10'end;'#10 +
    'procedure RunAll;'#10'var'#10 +
    '  L: TList<TOrder>;'#10'  OL: TObjectList<TOrder>;'#10'  D: TDictionary<string, TOrder>;'#10 +
    '  OD: TObjectDictionary<string, TOrder>;'#10'  IL: IList<TOrder>;'#10'  ID: IDictionary<string, TOrder>;'#10 +
    '  B: TBox<TOrder>;'#10'  M: TMaker;'#10'  O: TOrder;'#10'  P: TPair<string, TOrder>;'#10'  X: TObject;'#10 +
    'begin'#10 +
    '  O := TOrder.Create;'#10'  O.Plain;'#10 +
    '  L := TList<TOrder>.Create;'#10'  L[0].ListIndex;'#10'  L.First.ListFirst;'#10'  L.Last.ListLast;'#10 +
    '  for O in L do'#10'    O.ListForIn;'#10 +
    '  OL := TObjectList<TOrder>.Create;'#10'  OL[0].ObjListIndex;'#10 +
    '  D := TDictionary<string, TOrder>.Create;'#10'  D[''k''].DictIndex;'#10'  D.Items[''k''].DictItems;'#10 +
    '  for O in D.Values do'#10'    O.DictValues;'#10 +
    '  OD := TObjectDictionary<string, TOrder>.Create;'#10'  OD[''k''].ObjDictIndex;'#10 +
    '  IL := TCollections.CreateList<TOrder>;'#10'  IL[0].IListIndex;'#10'  IL.First.IListFirst;'#10 +
    '  IL.Last.IListLast;'#10'  for O in IL do'#10'    O.IListForIn;'#10 +
    '  ID := TCollections.CreateDictionary<string, TOrder>;'#10'  ID[''k''].IDictIndex;'#10 +
    '  for O in ID.Values do'#10'    O.IDictValues;'#10 +
    '  for P in ID do'#10'    P.Value.PairValue;'#10 +
    '  B := TBox<TOrder>.Create;'#10'  B.Get.BoxGet;'#10'  B.Item.BoxItem;'#10 +
    '  M := TMaker.Create;'#10'  M.Make<TOrder>.MakeOne;'#10'  M.MakeList<TOrder>.First.MakeListFirst;'#10 +
    '  X := L;'#10'  TList<TOrder>(X).First.CastFirst;'#10'  TList<TOrder>(X)[0].CastIndex;'#10 +
    '  TList<TOrder>(X).First.NoSuchMember;'#10 +
    '  GlobalContainer.RegisterType<TOrder>.AsSingleton;'#10 +
    '  GlobalContainer.RegisterType<TOrder>.Implements<IOrder>.AsSingletonPerThread;'#10 +
    'end;'#10'end.'#10;

function Engine(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, '', STEP_TIMEOUT_MS);
end;

procedure TDLV220X8GenericMembers.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v220x8');
  try
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, PROG + '.dpr'), DPR);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'X8Cases.pas'), CASES);
    FDb:= TPath.Combine(FWork, 'x8.sqlite');
    var Ix: TDLProcResult:= Engine(['index', '--project', TPath.Combine(FWork, PROG + '.dpr'), '--db', FDb,
      '--library-db', LIBRARY_DB]);
    if not TFile.Exists(FDb) then
      raise EX8Setup.Create('index made no db: ' + Copy(Ix.Both, 1, MSG_LEN));
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-21 v220 X8: not swallowed: FSetupError keeps the message and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV220X8GenericMembers.TearDownFixture;
begin
  if FWork <> '' then
    TDLWorkDir.Drop(FWork);
end;

{ '<external target>|<qualified name of the call edge target>' of the call or member access named pName; the
  resolved row wins when the name has several refs (MAX: '|' sorts before any text) }
function TDLV220X8GenericMembers.Probe(const pName: string): string;
begin
  var Sql: string:= 'SELECT MAX(COALESCE(r.external_target, '''') || ''|'' || COALESCE(s.qualified_name, '''')) ' +
    'FROM refs r LEFT JOIN call_edges e ON e.ref_id = r.id LEFT JOIN symbols s ON s.id = e.target_symbol_id ' +
    'WHERE r.name_text = ''' + pName + ''' AND r.kind IN (''call'', ''member-access'')';
  var Run: TDLProcResult:= Engine(['sql', '--query', Sql, '--db', FDb, '--json']);
  var M: TMatch:= TRegEx.Match(Run.StdOut, '"rows"\s*:\s*\[\s*\[\s*"([^"]*)"');
  if not M.Success then
    raise EX8Setup.Create('sql gave no row for ' + pName + ': ' + Copy(Run.Both, 1, MSG_LEN));
  Result:= M.Groups[1].Value;
end;

procedure TDLV220X8GenericMembers.ElementMemberBinds(const pName: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(NO_TARGET + OWNER + pName, Probe(pName), pName);
end;

procedure TDLV220X8GenericMembers.FluentChainBinds(const pName, pTarget: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(pTarget + NO_TARGET, Probe(pName), pName);
end;

procedure TDLV220X8GenericMembers.UndeclaredElementMemberStaysUnbound;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(NO_TARGET, Probe('NoSuchMember'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220X8GenericMembers);

end.
