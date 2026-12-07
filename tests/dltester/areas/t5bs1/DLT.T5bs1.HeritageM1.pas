unit DLT.T5bs1.HeritageM1;

/// <summary>Twin of tests\heritage\run_all_m1_tests.ps1 (a wrapper over run_heritage_test, run_ancestry_test, run_typecat_test, run_typeaware_test and run_virtctor_test): heritage capture in symbols, cross-unit ancestry with --of, ResolveTypeCategory with alias chasing, the type-aware float / FreeAndNil / string-equality checks and the cross-unit virtual-method-in-constructor check.</summary>
/// <remarks>34 Checks of the five scripts (5 + 8 + 14 + 5 + 2) -> 34 tests, ids prefixed with the script. The heritage folder is copied (with its subfolders) to scratch and indexed as the runners index it. Each script indexes into its own DB (heritage, ancestry, typecat, typeaware, virtctor). The runners hard-code third_party\\dll-win64\\drag-lint.exe: the AGREE run therefore uses that engine copy placed over the worktree's third_party (see AGREE.txt). Spawned engine. Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_all_m1_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1HeritageM1Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1HeritageM1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  HER: array[0..4] of string = ('heritage: TFoo heritage = "TBar, IBaz"', 'heritage: IFoo heritage = "IBar"', 'heritage: TLone heritage empty', 'heritage: TQual heritage verbatim', 'heritage: TGen heritage verbatim');
  ANC: array[0..7] of string = ('ancestry: TChild ancestors include TBase', 'ancestry: TChild ancestors include TGrand (transitive, cross-unit)', 'ancestry: TChild ancestors include IBase (implemented iface)',
    'ancestry: IChild ancestors include IBase (cross-unit iface parent)', 'ancestry: TBase edge resolved to a class symbol', 'ancestry: TGrand has no ancestors',
    'ancestry: TChild descends TGrand (class chain)', 'ancestry: TChild implements IBase (interface)');
  ANC9 = 'ancestry: TChild not descended from TUnrelated';
  CAT: array[0..13] of string = ('typecat: Double -> float', 'typecat: Single -> float', 'typecat: string -> string', 'typecat: Integer -> ordinal', 'typecat: Boolean -> boolean',
    'typecat: Char -> char', 'typecat: Pointer -> pointer', 'typecat: PChar -> pointer', 'typecat: TFoo -> class', 'typecat: IFoo -> interface', 'typecat: TColor -> enum',
    'typecat: TMyFloat -> float (alias->intrinsic)', 'typecat: TMyAlias -> float (alias->alias->float)', 'typecat: TNoSuchType -> unknown');
  CATNAMES: array[0..13] of string = ('Double', 'Single', 'string', 'Integer', 'Boolean', 'Char', 'Pointer', 'PChar', 'TFoo', 'IFoo', 'TColor', 'TMyFloat', 'TMyAlias', 'TNoSuchType');
  CATWANT: array[0..13] of string = ('float', 'float', 'string', 'ordinal', 'boolean', 'char', 'pointer', 'pointer', 'class', 'interface', 'enum', 'float', 'float', 'unknown');
  TA: array[0..4] of string = ('typeaware: float-equality fires on alias-to-Double (line 30)', 'typeaware: freeandnil fires on non-I-prefix interface (line 31)',
    'typeaware: freeandnil SUPPRESSED on I-prefix class (line 32)', 'typeaware: string-equality NOT on integer = (line 18)', 'typeaware: string-equality fires on string = (line 19)');
  VC: array[0..1] of string = ('virtctor: fires on inherited virtual VVirt (line 23)', 'virtctor: does NOT fire on non-virtual VPlain (line 24)');

/// <summary>Ids of all 34 checks in script order.</summary>
function AllIds: TArray<string>;
begin
  Result:= nil;
  for var S: string in HER do
    Result:= Result + [S];
  for var S: string in ANC do
    Result:= Result + [S];
  Result:= Result + [ANC9];
  for var S: string in CAT do
    Result:= Result + [S];
  for var S: string in TA do
    Result:= Result + [S];
  for var S: string in VC do
    Result:= Result + [S];
end;

/// <summary>Parses the JSON part of a text from its first opening character.</summary>
function JsonFrom(const pText: string; pOpen: Char): TJSONValue;
begin
  var I: Integer:= pText.IndexOf(pOpen);
  Result:= (if I < 0 then nil else TJSONObject.ParseJSONValue(pText.Substring(I)));
end;

/// <summary>Runs a check-ast file lint and returns "rule:line" keys.</summary>
function CheckAst(pFx: TC4Fx; const pFile, pDb: string): TArray<string>;
begin
  Result:= nil;
  var J: TJSONValue:= JsonFrom(TT3.Go(pFx, ['check-ast', pFile, '--db', pDb, '--format', 'json']).StdOut, '[');
  try
    if J is TJSONArray then
      for var V: TJSONValue in TJSONArray(J) do
        Result:= Result + [C4Str(V, 'rule') + ':' + C4Str(V, 'start_line')];
  finally
    J.Free;
  end;
end;

/// <summary>Whether the key list holds rule:line.</summary>
function HasKey(const pKeys: TArray<string>; const pRule: string; pLine: Integer): Boolean;
begin
  Result:= False;
  for var K: string in pKeys do
    if K = pRule + ':' + IntToStr(pLine) then
      Exit(True);
end;

procedure TDLT5bs1HeritageM1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs1m1');
  try
    Fx.CopyFixture('tests\heritage', 'her');
    var Hdb: string:= Fx.P('heritage.sqlite');
    TT3.Go(Fx, ['index', Fx.P('her'), '--db', Hdb]);
    // heritage
    var Heritage: TFunc<string, string>:=
      function(pSym: string): string
      begin
        Result:= '<no-json>';
        var J: TJSONValue:= JsonFrom(TT3.Go(Fx, ['query', '--name', pSym, '--db', Hdb, '--json']).StdOut, '[');
        try
          if J is TJSONArray then
          begin
            Result:= '<no-row>';
            for var V: TJSONValue in TJSONArray(J) do
              if C4Str(V, 'name') = pSym then
              begin
                Result:= (if V.FindValue('heritage') = nil then '<no-field>' else C4Str(V, 'heritage'));
                Break;
              end;
          end;
        finally
          J.Free;
        end;
      end;
    FRec.Add(HER[0], Heritage('TFoo') = 'TBar, IBaz', Heritage('TFoo'));
    FRec.Add(HER[1], Heritage('IFoo') = 'IBar', Heritage('IFoo'));
    FRec.Add(HER[2], (Heritage('TLone') = '') or (Heritage('TLone') = '<no-field>'), Heritage('TLone'));
    FRec.Add(HER[3], Heritage('TQual') = 'System.Classes.TComponent', Heritage('TQual'));
    FRec.Add(HER[4], Heritage('TGen') = 'TBar, IList<IBaz>', Heritage('TGen'));
    // ancestry
    var Adb: string:= Fx.P('ancestry.sqlite');
    TT3.Go(Fx, ['index', Fx.P('her\ancestry'), '--db', Adb]);
    var Names: TFunc<string, TArray<string>>:=
      function(pSym: string): TArray<string>
      begin
        Result:= nil;
        var J: TJSONValue:= JsonFrom(TT3.Go(Fx, ['query', 'ancestors', '--name', pSym, '--db', Adb, '--json']).StdOut, '{');
        try
          var A: TJSONValue:= (if J = nil then nil else J.FindValue('ancestors'));
          if A is TJSONArray then
            for var V: TJSONValue in TJSONArray(A) do
              Result:= Result + [C4Str(V, 'name')];
        finally
          J.Free;
        end;
      end;
    var Tchild: TArray<string>:= Names('TChild');
    var Ichild: TArray<string>:= Names('IChild');
    FRec.Add(ANC[0], TTwinKit.Has(Tchild, 'TBase'));
    FRec.Add(ANC[1], TTwinKit.Has(Tchild, 'TGrand'));
    FRec.Add(ANC[2], TTwinKit.Has(Tchild, 'IBase'));
    FRec.Add(ANC[3], TTwinKit.Has(Ichild, 'IBase'));
    var Edge: Boolean:= False;
    var Je: TJSONValue:= JsonFrom(TT3.Go(Fx, ['query', 'ancestors', '--name', 'TChild', '--db', Adb, '--json']).StdOut, '{');
    try
      var Ea: TJSONValue:= (if Je = nil then nil else Je.FindValue('ancestors'));
      if Ea is TJSONArray then
        for var V: TJSONValue in TJSONArray(Ea) do
          if (C4Str(V, 'name') = 'TBase') and (C4Str(V, 'kind') = 'class') and (V.FindValue('resolved') is TJSONTrue) then
          begin
            Edge:= True;
            Break;
          end;
    finally
      Je.Free;
    end;
    FRec.Add(ANC[4], Edge);
    FRec.Add(ANC[5], Length(Names('TGrand')) = 0);
    var Of_: TFunc<string, string, TArray<Boolean>>:=
      function(pName, pOf: string): TArray<Boolean>
      begin
        Result:= [False, False];
        var J: TJSONValue:= JsonFrom(TT3.Go(Fx, ['query', 'ancestors', '--name', pName, '--of', pOf, '--db', Adb, '--json']).StdOut, '{');
        try
          if J <> nil then
            Result:= [J.FindValue('is_descendant') is TJSONTrue, J.FindValue('implements') is TJSONTrue];
        finally
          J.Free;
        end;
      end;
    var O1: TArray<Boolean>:= Of_('TChild', 'TGrand');
    var O2: TArray<Boolean>:= Of_('TChild', 'IBase');
    var O3: TArray<Boolean>:= Of_('TChild', 'TUnrelated');
    FRec.Add(ANC[6], O1[0] and not O1[1]);
    FRec.Add(ANC[7], O2[0] and O2[1]);
    FRec.Add(ANC9, not O3[0] and not O3[1]);
    // typecat
    var Cdb: string:= Fx.P('typecat.sqlite');
    TT3.Go(Fx, ['index', Fx.P('her\typecat.pas'), '--db', Cdb]);
    for var I: Integer:= 0 to High(CAT) do
    begin
      var CatV: string:= '<no-json>';
      var J: TJSONValue:= JsonFrom(TT3.Go(Fx, ['query', 'typecat', '--name', CATNAMES[I], '--db', Cdb, '--json']).StdOut, '{');
      try
        if J <> nil then
          CatV:= C4Str(J, 'category');
      finally
        J.Free;
      end;
      FRec.Add(CAT[I], CatV = CATWANT[I], CatV);
    end;
    // typeaware
    var Tdb: string:= Fx.P('typeaware.sqlite');
    TT3.Go(Fx, ['index', Fx.P('her\typeaware'), '--db', Tdb]);
    var Tc: TArray<string>:= CheckAst(Fx, Fx.P('her\typeaware\tc_store.pas'), Tdb);
    var Se: TArray<string>:= CheckAst(Fx, Fx.P('her\typeaware\se_store.pas'), Tdb);
    FRec.Add(TA[0], HasKey(Tc, 'float-equality-comparison', 30));
    FRec.Add(TA[1], HasKey(Tc, 'freeandnil-on-interface', 31));  // dl:ok large-magic-number@700d -- REVIEWED 2026-12-07 DTEST5B: expectation literal copied from the old runner check
    FRec.Add(TA[2], not HasKey(Tc, 'freeandnil-on-interface', 32));
    FRec.Add(TA[3], not HasKey(Se, 'string-equality-comparison', 18));  // dl:ok large-magic-number@6a49 -- REVIEWED 2026-12-07 DTEST5B: expectation literal copied from the old runner check
    FRec.Add(TA[4], HasKey(Se, 'string-equality-comparison', 19));  // dl:ok large-magic-number@1c87 -- REVIEWED 2026-12-07 DTEST5B: expectation literal copied from the old runner check
    // virtctor
    var Vdb: string:= Fx.P('virtctor.sqlite');
    TT3.Go(Fx, ['index', Fx.P('her\virtctor'), '--db', Vdb]);
    var VcKeys: TArray<string>:= CheckAst(Fx, Fx.P('her\virtctor\vchild.pas'), Vdb);
    FRec.Add(VC[0], HasKey(VcKeys, 'virtual-method-in-constructor', 23));  // dl:ok large-magic-number@0db1 -- REVIEWED 2026-12-07 DTEST5B: expectation literal copied from the old runner check
    FRec.Add(VC[1], not HasKey(VcKeys, 'virtual-method-in-constructor', 24));
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs1HeritageM1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs1HeritageM1Test.T1HeritageM1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HeritageM1Check', AllIds);
  TDUnitX.RegisterTestFixture(TDLT5bs1HeritageM1Test);

end.
