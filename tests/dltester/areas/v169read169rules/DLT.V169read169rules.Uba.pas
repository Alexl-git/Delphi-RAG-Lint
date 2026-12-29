unit DLT.V169read169rules.Uba;

/// <summary>1.69 READ169-RULES: used-before-assignment's method by-value arm on a receiver whose type name has
/// homonyms (INBOX-uba-library-homonym-ancestry parts 1 and 2). Fixture tests\lint\read169uba: a mini library
/// (lib\, indexed into its own DB and passed as --library-db) and three project units (proj\).</summary>
/// <remarks>
/// <para>Part 1: `L.Add(P)` with `L: TList&lt;Integer&gt;` fires when the unit's LAST used unit that declares
/// TList is System.Generics.Collections (its Add takes `const Value: T`); with Spring.Collections.Lists last,
/// whose Add takes `out`, it is silent.</para>
/// <para>Part 2: attaching the library never removes a project-class finding: TBag (no homonym) and the unit's
/// own TStringList (homonym of System.Classes.TStringList, which the unit uses) fire with and without the
/// library. A helper of an unrelated type with a method of the same name (the library's TArrayHelper.Add, the
/// project's TBag2Helper.Add) does not silence them; a helper OF the receiver's type (TBag2Helper on TBag2)
/// still does.</para>
/// <para>Findings are matched by the local's name in the message. Category v169read169rules.</para>
/// </remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>UBA homonym ancestry: the declaration the unit sees, by its uses order.</summary>
  [TestFixture]
  [Category('v169read169rules')]
  TDLTV169Read169UbaTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the mini library and the project once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1Read169UbaCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  CUba = 'used-before-assignment';

  CIds: array[0..8] of string = (
    'p1: TList<Integer>.Add(P) fires, Generics.Collections used last',
    'p1: no library, TList is unknown and silent',
    'p1: Spring used last, its Add(out) assigns P',
    'p2: TBag fires without the library',
    'p2: TBag fires with the library',
    'p2: own TStringList fires without the library',
    'p2: own TStringList fires with the library (own unit wins)',
    'p2: a helper of TBag2 still hides TBag2.Add (no library)',
    'p2: a helper of TBag2 still hides TBag2.Add (library)');

/// <summary>The used-before-assignment messages of one project unit, joined with '|'.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pDb">The project index.</param>
/// <param name="pLib">The library index, or 'none'.</param>
/// <param name="pUnit">The unit file name under proj\.</param>
/// <returns>The joined messages, '' when the rule reported nothing.</returns>
function UbaMsgs(pFx: TC4Fx; const pDb, pLib, pUnit: string): string;
begin
  Result:= '';
  for var F: TTwinFind in TT3.Finds(pFx, ['lint', pFx.P('proj\' + pUnit), '--db', pDb, '--library-db', pLib,
    '--rule', CUba]) do
    if F.Rule = CUba then
      Result:= Result + F.Msg + '|';
end;

/// <summary>True when the messages name the local (the rule quotes it lower-case).</summary>
/// <param name="pMsgs">Joined messages.</param>
/// <param name="pLocal">The local's name, lower-case.</param>
/// <returns>Whether a finding is about that local.</returns>
function Names(const pMsgs, pLocal: string): Boolean;
begin
  Result:= pMsgs.ToLower.Contains('"' + pLocal + '"');
end;

procedure TDLTV169Read169UbaTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('read169uba');
  try
    Fx.CopyFixture('tests\lint\read169uba');
    Fx.Put('drag-lint.json', '{}');
    var Lib: string:= Fx.P('lib.sqlite');
    var Db: string:= Fx.P('proj.sqlite');
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Lib, '--library-db', 'none']);
    TT3.Go(Fx, ['index', Fx.P('proj'), '--db', Db, '--library-db', 'none']);
    var GenLib: string:= UbaMsgs(Fx, Db, Lib, 'UbaGen.pas');
    var GenNo: string:= UbaMsgs(Fx, Db, 'none', 'UbaGen.pas');
    var SprLib: string:= UbaMsgs(Fx, Db, Lib, 'UbaSpring.pas');
    var PrjLib: string:= UbaMsgs(Fx, Db, Lib, 'UbaProj.pas');
    var PrjNo: string:= UbaMsgs(Fx, Db, 'none', 'UbaProj.pas');
    FRec.Add(CIds[0], Names(GenLib, 'p'), 'msgs: ' + GenLib);
    FRec.Add(CIds[1], GenNo = '', 'msgs: ' + GenNo);
    FRec.Add(CIds[2], SprLib = '', 'msgs: ' + SprLib);
    FRec.Add(CIds[3], Names(PrjNo, 'p2'), 'msgs: ' + PrjNo);
    FRec.Add(CIds[4], Names(PrjLib, 'p2'), 'msgs: ' + PrjLib);
    FRec.Add(CIds[5], Names(PrjNo, 'p3'), 'msgs: ' + PrjNo);
    FRec.Add(CIds[6], Names(PrjLib, 'p3'), 'msgs: ' + PrjLib);
    FRec.Add(CIds[7], not Names(PrjNo, 'p4'), 'msgs: ' + PrjNo);
    FRec.Add(CIds[8], not Names(PrjLib, 'p4'), 'msgs: ' + PrjLib);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV169Read169UbaTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV169Read169UbaTest.T1Read169UbaCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The check ids, in the order SetupFixture records them.</summary>
/// <returns>The ids.</returns>
function CheckIds: TArray<string>;
begin
  Result:= nil;
  for var S: string in CIds do
    Result:= Result + [S];
end;

initialization
  TC4Registry.Add('T1Read169UbaCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV169Read169UbaTest);

end.