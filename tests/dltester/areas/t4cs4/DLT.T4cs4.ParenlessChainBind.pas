unit DLT.T4cs4.ParenlessChainBind;

/// <summary>Twin of run_parenless_chain_bind.ps1 (lane 146 b8): in a plain dotted receiver (`H.Get.Next`) a segment that is a method of the current type stands for that method's RESULT when it is callable with no arguments and is the single certain candidate, so every later hop binds and gets a ref_types row; the walk still DECLINES on a method that needs an argument, a procedure and a function of an unknown type; a field of the name beats the method; a dotted type name keeps its answer.</summary>
/// <remarks>27 runner checks (index ran, rows read, 6 binds with a type = 12, 10 binds, 3 declines) -> 27 tests, 1:1; the ids are the runner's `Check "&lt;via&gt; binds|types|declines &lt;rcv&gt;.&lt;name&gt;"` names. Rows are read through the column names of `sql --json`, never by position. Spawned engine. Category t4cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_parenless_chain_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs4')]
  TDLT4cs4ParenlessChainBindTest = class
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
    procedure T1ChainBindCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T3s1.Common;

type
  /// <summary>One expectation of the runner: a Binds (with an optional type) or a Declines line.</summary>
  TS4Hop = record
    Declines: Boolean;
    Via, Name, Rcv, Want, Typ: string;
  end;

const
  ID_INDEX = 'index ran';
  ID_ROWS = 'rows read';
  NO_REF = '<no ref>';
  ROW_FLOOR = 20;

  SRC_B = '''
    unit uChainB;
    interface
    type
      TThing = class
        class function Make: TThing;
      end;
    implementation
    class function TThing.Make: TThing; begin Result := nil; end;
    end.
    ''';

  SRC_A = '''
    unit uChainA;
    interface
    uses uChainB;
    type
      TOther = class
        procedure Run;
      end;
      TWorker = class
        procedure Run;
        procedure Fill(pN: Integer);
        function Next: TWorker;
        function Defaulted(pN: Integer = 0): TWorker;
        function NeedsArg(pN: Integer): TWorker;
        function Lost: TNoSuchType;
        function Over: TWorker; overload;
        function Over(pN: Integer): TOther; overload;
        procedure Proc;
        function Virt: TWorker; virtual;
        function Sibling: TOther;
      end;
      TKid = class(TWorker)
        function Virt: TWorker; override;
      end;
      THider = class(TWorker)
      public
        Sibling: TWorker;
      end;
      TGet = class
        procedure Run;
      end;
      THolder = class
      private
        FW: TWorker;
        FK: TKid;
        FH: THider;
      public
        function Get: TWorker;
        function TGet: TWorker;
        procedure ViaParens;
        procedure ViaBare;
        procedure ViaTwo;
        procedure ViaEmptyCall;
        procedure ViaFill;
        procedure ViaField;
        procedure ViaHead;
        procedure ViaWith;
        procedure ViaDefaulted;
        procedure ViaOverload;
        procedure ViaNeedsArg;
        procedure ViaProc;
        procedure ViaLost;
        procedure ViaOverride;
        procedure ViaFieldWins;
        procedure ViaDottedType;
        procedure ViaNameIsAType;
      end;
    implementation
    procedure TOther.Run; begin end;
    procedure TWorker.Run; begin end;
    procedure TWorker.Fill(pN: Integer); begin end;
    function TWorker.Next: TWorker; begin Result := Self; end;
    function TWorker.Defaulted(pN: Integer): TWorker; begin Result := Self; end;
    function TWorker.NeedsArg(pN: Integer): TWorker; begin Result := Self; end;
    function TWorker.Lost: TNoSuchType; begin end;
    function TWorker.Over: TWorker; begin Result := Self; end;
    function TWorker.Over(pN: Integer): TOther; begin Result := nil; end;
    procedure TWorker.Proc; begin end;
    function TWorker.Virt: TWorker; begin Result := Self; end;
    function TWorker.Sibling: TOther; begin Result := nil; end;
    function TKid.Virt: TWorker; begin Result := Self; end;
    procedure TGet.Run; begin end;
    function THolder.Get: TWorker; begin Result := FW; end;
    function THolder.TGet: TWorker; begin Result := FW; end;
    procedure THolder.ViaParens;
    var H: THolder; X: TObject;
    begin
      X := H.Get().Next;
    end;
    procedure THolder.ViaBare;
    var H: THolder; X: TObject;
    begin
      X := H.Get.Next;
    end;
    procedure THolder.ViaTwo;
    var H: THolder; X: TObject;
    begin
      X := H.Get.Next.Next;
    end;
    procedure THolder.ViaEmptyCall;
    var H: THolder; X: TObject;
    begin
      X := H.Get.Next();
    end;
    procedure THolder.ViaFill;
    var H: THolder;
    begin
      H.Get.Next.Fill(1);
    end;
    procedure THolder.ViaField;
    begin
      FW.Next.Run;
    end;
    procedure THolder.ViaHead;
    begin
      Get.Next.Run;
    end;
    procedure THolder.ViaWith;
    var H: THolder;
    begin
      with H do Get.Next.Run;
    end;
    procedure THolder.ViaDefaulted;
    begin
      FW.Defaulted.Run;
    end;
    procedure THolder.ViaOverload;
    begin
      FW.Over.Run;
    end;
    procedure THolder.ViaNeedsArg;
    begin
      FW.NeedsArg.Run;
    end;
    procedure THolder.ViaProc;
    begin
      FW.Proc.Run;
    end;
    procedure THolder.ViaLost;
    begin
      FW.Lost.Run;
    end;
    procedure THolder.ViaOverride;
    begin
      FK.Virt.Run;
    end;
    procedure THolder.ViaFieldWins;
    begin
      FH.Sibling.Run;
    end;
    procedure THolder.ViaDottedType;
    begin
      uChainB.TThing.Make;
    end;
    procedure THolder.ViaNameIsAType;
    var H: THolder;
    begin
      H.TGet.Run;
    end;
    end.
    ''';

function Binds(const pVia, pName, pRcv, pWant: string; const pTyp: string = ''): TS4Hop;
begin
  Result.Declines:= False;
  Result.Via:= pVia;
  Result.Name:= pName;
  Result.Rcv:= pRcv;
  Result.Want:= pWant;
  Result.Typ:= pTyp;
end;

function Declines(const pVia, pName, pRcv: string): TS4Hop;
begin
  Result:= Binds(pVia, pName, pRcv, '');
  Result.Declines:= True;
end;

/// <summary>The runner's expectation list, in its order.</summary>
function Hops: TArray<TS4Hop>;
begin
  Result:= [
    Binds('ViaParens', 'Next', 'H.Get()', 'uChainA.TWorker.Next', 'uChainA.TWorker'),
    Binds('ViaBare', 'Next', 'H.Get', 'uChainA.TWorker.Next', 'uChainA.TWorker'),
    Binds('ViaTwo', 'Next', 'H.Get', 'uChainA.TWorker.Next', 'uChainA.TWorker'),
    Binds('ViaTwo', 'Next', 'H.Get.Next', 'uChainA.TWorker.Next', 'uChainA.TWorker'),
    Binds('ViaEmptyCall', 'Next', 'H.Get', 'uChainA.TWorker.Next', 'uChainA.TWorker'),
    Binds('ViaFill', 'Next', 'H.Get', 'uChainA.TWorker.Next', 'uChainA.TWorker'),
    Binds('ViaFill', 'Fill', 'H.Get.Next', 'uChainA.TWorker.Fill'),
    Binds('ViaField', 'Run', 'FW.Next', 'uChainA.TWorker.Run'),
    Binds('ViaHead', 'Run', 'Get.Next', 'uChainA.TWorker.Run'),
    Binds('ViaWith', 'Run', 'Get.Next', 'uChainA.TWorker.Run'),
    Binds('ViaDefaulted', 'Run', 'FW.Defaulted', 'uChainA.TWorker.Run'),
    Binds('ViaOverload', 'Run', 'FW.Over', 'uChainA.TWorker.Run'),
    Binds('ViaFieldWins', 'Run', 'FH.Sibling', 'uChainA.TWorker.Run'),
    Binds('ViaDottedType', 'Make', 'uChainB.TThing', 'uChainB.TThing.Make'),
    Binds('ViaNameIsAType', 'Run', 'H.TGet', 'uChainA.TWorker.Run'),
    Declines('ViaNeedsArg', 'Run', 'FW.NeedsArg'),
    Declines('ViaProc', 'Run', 'FW.Proc'),
    Declines('ViaLost', 'Run', 'FW.Lost'),
    Binds('ViaOverride', 'Run', 'FK.Virt', 'uChainA.TWorker.Run')];
end;

function IdBinds(const pH: TS4Hop): string;
begin
  Result:= pH.Via + ' binds ' + pH.Rcv + '.' + pH.Name;
end;

function IdTypes(const pH: TS4Hop): string;
begin
  Result:= pH.Via + ' types ' + pH.Rcv + '.' + pH.Name;
end;

function IdDeclines(const pH: TS4Hop): string;
begin
  Result:= pH.Via + ' declines ' + pH.Rcv + '.' + pH.Name;
end;

/// <summary>All check ids in the runner's order.</summary>
function AllIds: TArray<string>;
begin
  Result:= [ID_INDEX, ID_ROWS];
  for var H: TS4Hop in Hops do
    if H.Declines then
      Result:= Result + [IdDeclines(H)]
    else
    begin
      Result:= Result + [IdBinds(H)];
      if H.Typ <> '' then
        Result:= Result + [IdTypes(H)];
    end;
end;

/// <summary>The runner's Hop: the row of site pVia, hop pName, receiver pRcv; a bound row wins over its unbound twin.</summary>
/// <returns>The row index; -1 when there is none.</returns>
function FindHop(const pRows: TTwinRows; const pVia, pName, pRcv: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to pRows.Count - 1 do
    if pRows.Cell(I, 'encl').ToLower.EndsWith('.' + pVia.ToLower) and SameText(pRows.Cell(I, 'name'), pName)
      and SameText(pRows.Cell(I, 'rcv'), pRcv) then
    begin
      if pRows.Cell(I, 'sym') <> '-' then
        Exit(I);
      if Result < 0 then
        Result:= I;
    end;
end;

procedure TDLT4cs4ParenlessChainBindTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs4chain');
  try
    Fx.Put('uChainA.pas', SRC_A);
    Fx.Put('uChainB.pas', SRC_B);
    var Db: string:= Fx.P('t.sqlite');
    TT3.Go(Fx, ['index', Fx.Work, '--db', Db]);
    FRec.Add(ID_INDEX, TFile.Exists(Db), '');
    var Q: string:= 'select e.qualified_name as encl, r.kind, r.name_text as name, r.receiver_text as rcv, '
      + 'coalesce(t.qualified_name,''-'') as target, coalesce(ty.type_qname,''-'') as typ, coalesce(s.qualified_name,''-'') as sym '
      + 'from refs r join symbols e on e.id = r.enclosing_symbol_id '
      + 'left join call_edges ce on ce.ref_id = r.id left join symbols t on t.id = ce.target_symbol_id '
      + 'left join symbols s on s.id = r.symbol_id and r.symbol_id > 0 left join ref_types ty on ty.ref_id = r.id '
      + 'where r.receiver_text is not null and r.receiver_text <> '''' order by r.start_line, r.start_col';
    var Rows: TTwinRows:= TT3.Sql(Fx, Db, Q);
    FRec.Add(ID_ROWS, Rows.Count > ROW_FLOOR, 'rows=' + IntToStr(Rows.Count));
    for var H: TS4Hop in Hops do
    begin
      var I: Integer:= FindHop(Rows, H.Via, H.Name, H.Rcv);
      var Sym: string:= (if I >= 0 then Rows.Cell(I, 'sym') else NO_REF);
      if H.Declines then
        FRec.Add(IdDeclines(H), (I >= 0) and (Sym = '-') and (Rows.Cell(I, 'target') = '-'), 'got ' + Sym)
      else
      begin
        FRec.Add(IdBinds(H), (I >= 0) and (Sym = H.Want), 'got ' + Sym);
        if H.Typ <> '' then
          FRec.Add(IdTypes(H), (if I >= 0 then Rows.Cell(I, 'typ') else NO_REF) = H.Typ, 'got ' + (if I >= 0 then Rows.Cell(I, 'typ') else NO_REF));
      end;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs4ParenlessChainBindTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs4ParenlessChainBindTest.T1ChainBindCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ChainBindCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4cs4ParenlessChainBindTest);

end.
