unit DLT.T4fs5.Refs142Shapes;

/// <summary>Twin of run_refs_142_shapes.ps1: the five ref shapes of the 1.42 `refs` lane on one fixture -- HARDCAST-CALL (a hard cast TEnum(X) is a 'call' ref bound to the enum, bucketed under `types` by `usages`), EXT-PARENCAST-REF (member after a parenthesised as-cast), EXT-PROCFIELD-WRITE (dotted-lhs write of an anonymous procedure), EXT-REFFUNC-RET (return type of `reference to function`) and EXT-CONSTINIT-READ (untyped const initializer), plus the uses-audit symptoms with a positive MOVE control.</summary>
/// <remarks>Same 16 checks as the runner (1:1). Spawned CLI calls (index, usages --json, sql --json, uses-audit) on a scratch fixture DB; the runner was listed lsp/serve-blocked by a keyword match only. The sql rows are POSITIONAL arrays. Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_refs_142_shapes.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5Refs142ShapesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1Refs142Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  SrcA = 'unit uPrA;'#10#10'interface'#10#10'const'#10'  PR_VERSION = ''1.0'';'#10'type'#10'  TPrKind = (pkA, pkB);'#10'  TPrShape = class'#10'    Name: string;'#10'  end;'#10'  IPrStore = interface'#10 +
    '    procedure Touch;'#10'  end;'#10'  TPrHdr = record'#10'    CommandID: Integer;'#10'  end;'#10'  TPrHost = record'#10'    FeedHarvest: TProc<TArray<string>>;'#10'  end;'#10#10 +
    'function PrTwin(pN: Integer): Integer;'#10#10'implementation'#10#10'function PrTwin(pN: Integer): Integer;'#10'begin'#10'  Result:= pN;'#10'end;'#10#10'end.'#10;
  SrcB = 'unit uPrB;'#10#10'interface'#10#10'uses System.SysUtils, uPrA;'#10#10'procedure Run(pShape: TObject; const pHdr: TPrHdr);'#10#10'implementation'#10#10 +
    'procedure Run(pShape: TObject; const pHdr: TPrHdr);'#10'var'#10'  K: TPrKind;'#10'  N: Integer;'#10'  LHost: TPrHost;'#10'begin'#10'  K:= TPrKind(pHdr.CommandID);'#10 +
    '  N:= PrTwin(Ord(K));'#10'  Writeln((pShape as TPrShape).Name, N);'#10'  LHost.FeedHarvest:= procedure(APaths: TArray<string>)'#10'    var'#10'      LErrs: TArray<string>;'#10 +
    '    begin'#10'      LErrs:= APaths;'#10'    end;'#10'end;'#10#10'end.'#10;
  SrcConst = 'unit uPrConst;'#10#10'interface'#10#10'uses uPrA;'#10#10'const'#10'  VERSION = PR_VERSION;'#10#10'implementation'#10#10'end.'#10;
  SrcRefFn = 'unit uPrRefFn;'#10#10'interface'#10#10'uses uPrA;'#10#10'type'#10'  TPrOpener = reference to function(const pPath: string): IPrStore;'#10#10'implementation'#10#10'end.'#10;
  SrcMove = 'unit uPrMove;'#10#10'interface'#10#10'uses uPrA;'#10#10'function MoveMe: string;'#10#10'implementation'#10#10'function MoveMe: string;'#10'begin'#10'  Result:= PR_VERSION;'#10'end;'#10#10'end.'#10;
  Query = 'select f.path, r.name_text, r.kind, r.start_line, coalesce(r.receiver_text, ''''), coalesce(s.kind, '''') from refs r join files f on f.id = r.file_id ' +
    'left join symbols s on s.id = r.symbol_id';

type
  /// <summary>One ref row (positional sql columns).</summary>
  TRefRow = record
    UnitName: string;
    Name: string;
    Kind: string;
    Line: Integer;
    Rcv: string;
    SymKind: string;
  end;

/// <summary>The 1-based lines of pArr elements of file base name pFile ('' list when none).</summary>
function LinesOf(pU: TJSONValue; const pBucket, pFile: string): TArray<Integer>;
begin
  Result:= nil;
  for var V: TJSONValue in TT4s1.Arr(pU, pBucket) do
    if SameText(TPath.GetFileNameWithoutExtension(TT4s1.Str(V, 'file')), pFile) then
      Result:= Result + [StrToIntDef(TT4s1.Str(V, 'line'), -1)];
end;

function HasLine(const pLines: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var L: Integer in pLines do
    if L = pLine then
      Exit(True);
end;

function JoinLines(const pLines: TArray<Integer>): string;
begin
  Result:= '';
  for var L: Integer in pLines do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(L);
end;

function Usages(pFx: TC4Fx; const pName: string): TJSONValue;
begin
  Result:= TJSONObject.ParseJSONValue(TT3.Go(pFx, ['usages', '--name', pName, '--db', TT4fDb.Guard(pFx.Db), '--json']).StdOut.Trim);
end;

function Sel(const pRows: TArray<TRefRow>; const pFile, pName, pKind: string; pLine: Integer): TArray<TRefRow>;
begin
  Result:= nil;
  for var R: TRefRow in pRows do
    if (R.UnitName = pFile) and (R.Name = pName) and (R.Kind = pKind) and (R.Line = pLine) then
      Result:= Result + [R];
end;

function Audit(pFx: TC4Fx; const pUnit: string): string;
begin
  Result:= TT3.Go(pFx, ['uses-audit', pFx.P('src\' + pUnit + '.pas'), '--db', TT4fDb.Guard(pFx.Db)]).StdOut;
end;

procedure TDLT4fs5Refs142ShapesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs5-refs142');
  try
    Fx.Put('src\uPrA.pas', SrcA);
    Fx.Put('src\uPrB.pas', SrcB);
    Fx.Put('src\uPrConst.pas', SrcConst);
    Fx.Put('src\uPrRefFn.pas', SrcRefFn);
    Fx.Put('src\uPrMove.pas', SrcMove);
    var Ix: Integer:= TT4s1.Idx(Fx, Fx.P('src'), '');
    FRec.Add('index exits 0', Ix = 0, 'exit=' + IntToStr(Ix));
    var Rows: TArray<TRefRow>:= nil;
    var J: TJSONValue:= TJSONObject.ParseJSONValue(TT3.Go(Fx, ['sql', '--db', TT4fDb.Guard(Fx.Db), '--query', Query, '--json']).StdOut.Trim);
    try
      for var Rw: TJSONValue in TT4s1.Arr(J, 'rows') do
        if Rw is TJSONArray then
        begin
          var A: TJSONArray:= TJSONArray(Rw);
          var R: TRefRow;
          R.UnitName:= TPath.GetFileNameWithoutExtension(A.Items[0].Value);
          R.Name:= A.Items[1].Value;
          R.Kind:= A.Items[2].Value;
          R.Line:= StrToIntDef(A.Items[3].Value, -1);
          R.Rcv:= A.Items[4].Value;
          R.SymKind:= A.Items[5].Value;
          Rows:= Rows + [R];
        end;
    finally
      J.Free;
    end;
    FRec.Add('refs were read for the fixture (premise)', Length(Rows) > 10, 'rows=' + IntToStr(Length(Rows)));
    // HARDCAST-CALL
    var Cast: TArray<TRefRow>:= Sel(Rows, 'uPrB', 'TPrKind', 'call', 17);
    FRec.Add('CONTROL: the cast ref is still kind call, bound to the enum', (Length(Cast) = 1) and (Cast[0].SymKind = 'enum'),
      'n=' + IntToStr(Length(Cast)) + ' sym=' + (if Length(Cast) > 0 then Cast[0].SymKind else ''));
    var U: TJSONValue:= Usages(Fx, 'TPrKind');
    try
      FRec.Add('usages TPrKind answered JSON (premise)', U <> nil);
      FRec.Add('usages TPrKind: the cast at uPrB:17 is NOT under calls', not HasLine(LinesOf(U, 'calls', 'uPrB'), 17), 'calls=' + JoinLines(LinesOf(U, 'calls', 'uPrB')));
      FRec.Add('usages TPrKind: the cast at uPrB:17 IS under types', HasLine(LinesOf(U, 'types', 'uPrB'), 17), 'types=' + JoinLines(LinesOf(U, 'types', 'uPrB')));
      FRec.Add('usages TPrKind: the local var type at uPrB:13 stays under types', HasLine(LinesOf(U, 'types', 'uPrB'), 13));
    finally
      U.Free;
    end;
    var T: TJSONValue:= Usages(Fx, 'PrTwin');
    try
      FRec.Add('CONTROL: PrTwin(Ord(K)) (a real one-arg call) stays under calls', HasLine(LinesOf(T, 'calls', 'uPrB'), 18), 'calls=' + JoinLines(LinesOf(T, 'calls', 'uPrB')));
    finally
      T.Free;
    end;
    // EXT-PARENCAST-REF
    var Pc: TArray<TRefRow>:= Sel(Rows, 'uPrB', 'Name', 'member-access', 19);
    FRec.Add('(pShape as TPrShape).Name has ONE member-access ref', Length(Pc) = 1, 'n=' + IntToStr(Length(Pc)));
    FRec.Add('... with receiver text (pShape as TPrShape)', (Length(Pc) = 1) and (Pc[0].Rcv = '(pShape as TPrShape)'), 'rcv=' + (if Length(Pc) > 0 then Pc[0].Rcv else ''));
    // EXT-PROCFIELD-WRITE
    var F: TJSONValue:= Usages(Fx, 'FeedHarvest');
    try
      FRec.Add('usages FeedHarvest: uPrB:20 is a write', HasLine(LinesOf(F, 'writes', 'uPrB'), 20), 'writes=' + JoinLines(LinesOf(F, 'writes', 'uPrB')) + ' calls=' + JoinLines(LinesOf(F, 'calls', 'uPrB')));
    finally
      F.Free;
    end;
    FRec.Add('IPrStore has a type_use ref at uPrRefFn:8', Length(Sel(Rows, 'uPrRefFn', 'IPrStore', 'type_use', 8)) = 1);
    FRec.Add('PR_VERSION has a read ref at uPrConst:8', Length(Sel(Rows, 'uPrConst', 'PR_VERSION', 'read', 8)) = 1);
    // uses-audit
    var AuMove: string:= Audit(Fx, 'uPrMove');
    var AuConst: string:= Audit(Fx, 'uPrConst');
    var AuRef: string:= Audit(Fx, 'uPrRefFn');
    FRec.Add('CONTROL: uPrMove (uPrA used only in implementation) IS a MOVE candidate', TRegEx.IsMatch(AuMove, 'uPrA\s+--.*MOVE', [roIgnoreCase]), AuMove.Trim);
    FRec.Add('uPrConst (VERSION = PR_VERSION) is NOT a MOVE candidate', not TRegEx.IsMatch(AuConst, 'uPrA\s+--.*MOVE', [roIgnoreCase]), AuConst.Trim);
    FRec.Add('uPrRefFn (reference to function: IPrStore) is NOT a MOVE candidate', not TRegEx.IsMatch(AuRef, 'uPrA\s+--.*MOVE', [roIgnoreCase]), AuRef.Trim);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs5Refs142ShapesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5Refs142ShapesTest.T1Refs142Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Refs142Check', ['index exits 0', 'refs were read for the fixture (premise)', 'CONTROL: the cast ref is still kind call, bound to the enum', 'usages TPrKind answered JSON (premise)',
    'usages TPrKind: the cast at uPrB:17 is NOT under calls', 'usages TPrKind: the cast at uPrB:17 IS under types', 'usages TPrKind: the local var type at uPrB:13 stays under types',
    'CONTROL: PrTwin(Ord(K)) (a real one-arg call) stays under calls', '(pShape as TPrShape).Name has ONE member-access ref', '... with receiver text (pShape as TPrShape)',
    'usages FeedHarvest: uPrB:20 is a write', 'IPrStore has a type_use ref at uPrRefFn:8', 'PR_VERSION has a read ref at uPrConst:8',
    'CONTROL: uPrMove (uPrA used only in implementation) IS a MOVE candidate', 'uPrConst (VERSION = PR_VERSION) is NOT a MOVE candidate',
    'uPrRefFn (reference to function: IPrStore) is NOT a MOVE candidate']);
  TDUnitX.RegisterTestFixture(TDLT4fs5Refs142ShapesTest);

end.
