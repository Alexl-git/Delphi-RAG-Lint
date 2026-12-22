unit DLT.T5as4.InlineVarCtorBind;

/// <summary>Twin of run_inline_var_ctor_bind.ps1 (1.43 INLINE-VAR-CTOR-UNTYPED): `var X := TFoo.Create` types X as TFoo (constructor, class function, unit-qualified, generic, multi-line, function results, casts, chained locals) and every trap case (N1..N14) stays unbound, each at its marker line of uUse.pas.</summary>
/// <remarks>The fixture (uDefs, uAmb1, uAmb2, uUse, App.dpr) is written by the twin from the runner's text; the call sites are read from the project index with `sql --json` (call_edges target and refs.receiver_type_text). 32 runner checks -> 32 tests, 1:1 (c01 index built; c02..c16 the 15 bind cases C1 R1..R10 S1..S4; c17 N2, c18 R11, c19 R8N, c20 N1; c21..c32 the 12 unbound traps N3..N14). The index is spawned (resolver state is per process). Category t5as4.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: the unit is outside the lane index
  DLT.T2c4.Common;

type
  /// <summary>run_inline_var_ctor_bind.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as4')]
  TDLT5as4InlineVarCtorBindTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixture, indexes it as a project and reads every marked call once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('V the fixture index was built', 'c01')]
    [TestCase('C1  Bar binds uDefs.TFoo.Bar', 'c02')]
    [TestCase('R1  Bar binds uDefs.TFoo.Bar', 'c03')]
    [TestCase('R2  Bar binds uDefs.TFoo.Bar', 'c04')]
    [TestCase('R3  Bar binds uDefs.TKid.Bar', 'c05')]
    [TestCase('R4  Bar binds uDefs.TFoo.Bar', 'c06')]
    [TestCase('R5  Ping binds uDefs.TInner.Ping', 'c07')]
    [TestCase('R6  Bar binds uDefs.TFoo.Bar', 'c08')]
    [TestCase('R7  Put binds uDefs.TBox.Put', 'c09')]
    [TestCase('R8  Ping binds uDefs.TInner.Ping', 'c10')]
    [TestCase('R9  Bar binds uDefs.TFoo.Bar', 'c11')]
    [TestCase('R10  Base binds uDefs.TBase.Base', 'c12')]
    [TestCase('S1  Bar binds uDefs.TFoo.Bar', 'c13')]
    [TestCase('S2  Ping binds uDefs.TInner.Ping', 'c14')]
    [TestCase('S3  Bar binds uDefs.TFoo.Bar', 'c15')]
    [TestCase('S4  Ping binds uDefs.TInner.Ping', 'c16')]
    [TestCase('N2 a cast after the chain types X as the cast: no edge, type text IThing', 'c17')]
    [TestCase('R11 a type the project does not declare: no edge, its NAME is recorded', 'c18')]
    [TestCase('R8N TFac.Create is a class FUNCTION: X is a TInner, never a TFac', 'c19')]
    [TestCase('N1 two used units declare TAmb: the last-used unit wins -> uAmb2.TAmb.Bar', 'c20')]
    [TestCase('N3  Bar stays unbound: a call around the constructor types X as F''s TObject result', 'c21')]
    [TestCase('N4  Bar stays unbound: a for-in var is the element type', 'c22')]
    [TestCase('N5  Bar stays unbound: a self reference is not a type', 'c23')]
    [TestCase('N6  Bar stays unbound: a local value shadows the type of the name', 'c24')]
    [TestCase('N7  Bar stays unbound: a member the chain does not declare', 'c25')]
    [TestCase('N8  Add stays unbound: an unknown head that does not read as a type name', 'c26')]
    [TestCase('N9  Bar stays unbound: overloads that disagree on the return type', 'c27')]
    [TestCase('N10  Mk stays unbound: a self reference, which must also terminate', 'c28')]
    [TestCase('N11  Bar stays unbound: a generic parameter is not a type name', 'c29')]
    [TestCase('N12  Bar stays unbound: a procedure yields nothing', 'c30')]
    [TestCase('N13  Bar stays unbound: the return type is ambiguous where the local reads it', 'c31')]
    [TestCase('N14  Bar stays unbound: a local value shadows the routine of the name', 'c32')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Json,
  DLT.WorkDir,
  DLT.CR.G3Util,
  DLT.T5as4.Common;

type
  /// <summary>One bind case: marker, called name and the qualified target.</summary>
  TBindCase = record
    Marker: string;
    Name: string;
    Target: string;
  end;

  /// <summary>One unbound trap: marker, called name and the receiver type text the site must carry ('' = untyped).</summary>
  TTrapCase = record
    Marker: string;
    Name: string;
    Rtt: string;
  end;

const
  BINDS: array[0..14] of TBindCase = (
    (Marker: 'C1'; Name: 'Bar'; Target: 'uDefs.TFoo.Bar'),
    (Marker: 'R1'; Name: 'Bar'; Target: 'uDefs.TFoo.Bar'),
    (Marker: 'R2'; Name: 'Bar'; Target: 'uDefs.TFoo.Bar'),
    (Marker: 'R3'; Name: 'Bar'; Target: 'uDefs.TKid.Bar'),
    (Marker: 'R4'; Name: 'Bar'; Target: 'uDefs.TFoo.Bar'),
    (Marker: 'R5'; Name: 'Ping'; Target: 'uDefs.TInner.Ping'),
    (Marker: 'R6'; Name: 'Bar'; Target: 'uDefs.TFoo.Bar'),
    (Marker: 'R7'; Name: 'Put'; Target: 'uDefs.TBox.Put'),
    (Marker: 'R8'; Name: 'Ping'; Target: 'uDefs.TInner.Ping'),
    (Marker: 'R9'; Name: 'Bar'; Target: 'uDefs.TFoo.Bar'),
    (Marker: 'R10'; Name: 'Base'; Target: 'uDefs.TBase.Base'),
    (Marker: 'S1'; Name: 'Bar'; Target: 'uDefs.TFoo.Bar'),
    (Marker: 'S2'; Name: 'Ping'; Target: 'uDefs.TInner.Ping'),
    (Marker: 'S3'; Name: 'Bar'; Target: 'uDefs.TFoo.Bar'),
    (Marker: 'S4'; Name: 'Ping'; Target: 'uDefs.TInner.Ping'));
  TRAPS: array[0..11] of TTrapCase = (
    (Marker: 'N3'; Name: 'Bar'; Rtt: 'TObject'),
    (Marker: 'N4'; Name: 'Bar'; Rtt: ''),
    (Marker: 'N5'; Name: 'Bar'; Rtt: ''),
    (Marker: 'N6'; Name: 'Bar'; Rtt: ''),
    (Marker: 'N7'; Name: 'Bar'; Rtt: ''),
    (Marker: 'N8'; Name: 'Add'; Rtt: ''),
    (Marker: 'N9'; Name: 'Bar'; Rtt: ''),
    (Marker: 'N10'; Name: 'Mk'; Rtt: ''),
    (Marker: 'N11'; Name: 'Bar'; Rtt: ''),
    (Marker: 'N12'; Name: 'Bar'; Rtt: ''),
    (Marker: 'N13'; Name: 'Bar'; Rtt: ''),
    (Marker: 'N14'; Name: 'Bar'; Rtt: ''));

/// <summary>CallAt: the call rows (receiver type text, bound target) of one marked line of uUse.pas.</summary>
function CallAt(const pDb, pWork, pUse, pMarker, pName: string): TDLSqlResult;
begin
  var Ln: Integer:= TG3.LineOfMarker(pUse, pMarker);
  Result:= TT4.Sql(pDb, pWork, 'SELECT r.id AS id, r.receiver_type_text AS rtt, (SELECT t.qualified_name FROM call_edges ce JOIN symbols t ON t.id = ce.target_symbol_id ' +
    'WHERE ce.ref_id = r.id) AS tq FROM refs r JOIN files f ON f.id = r.file_id WHERE r.kind = ''call'' AND r.name_text = ''' + pName +
    ''' AND r.start_line = ' + IntToStr(Ln) + ' AND f.path LIKE ''%\uUse.pas''');
end;

/// <summary>True when the call rows are exactly one, unbound, with the given receiver type text.</summary>
function UnboundWith(const pRes: TDLSqlResult; const pRtt: string): Boolean;
begin
  Result:= (pRes.RowCount = 1) and (pRes.Cell(0, 'tq') = '') and SameText(pRes.Cell(0, 'rtt'), pRtt);
end;

procedure TDLT5as4InlineVarCtorBindTest.SetupFixture;  // dl:ok method-too-long@c8d8 -- REVIEWED 2026-12-07 DTEST5A 1:1 mirror of one runner scenario
begin
  FRec:= TC4Rec.Create;
  var Work: string:= TDLWorkDir.New('t5inlinevar');
  var Src: string:= TPath.Combine(Work, 'src');
  TDirectory.CreateDirectory(Src);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'uDefs.pas'), '''
      unit uDefs;

      interface

      type
        TInner = class
        public
          procedure Ping;
        end;

        TFoo = class
        public
          Inner: TInner;
          constructor Create; overload;
          constructor Create(N: Integer; const S: string); overload;
          constructor Make(const S: string);
          function Mk(const S: string): TInner;
          procedure Bar;
        end;

        TBase = class
        public
          procedure Base;
        end;

        TKid = class(TBase)
        public
          procedure Bar;
        end;

        TBox<T> = class
        public
          procedure Put;
          function Get(I: Integer): T;
        end;

        TFac = class
        public
          class function Create: TInner;
          procedure Bar;
        end;

      function F(O: TObject): TObject;
      function GetFoo(N: Integer): TFoo;
      function Over(N: Integer): TFoo; overload;
      function Over(const S: string): TInner; overload;
      procedure NoRet(N: Integer);

      implementation

      procedure TInner.Ping; begin end;
      constructor TFoo.Create; begin end;
      constructor TFoo.Create(N: Integer; const S: string); begin end;
      constructor TFoo.Make(const S: string); begin end;
      procedure TFoo.Bar; begin end;
      procedure TBase.Base; begin end;
      procedure TKid.Bar; begin end;
      procedure TBox<T>.Put; begin end;
      class function TFac.Create: TInner; begin Result := nil; end;
      procedure TFac.Bar; begin end;
      function F(O: TObject): TObject; begin Result := O; end;
      function GetFoo(N: Integer): TFoo; begin Result := nil; end;
      function Over(N: Integer): TFoo; begin Result := nil; end;
      function Over(const S: string): TInner; begin Result := nil; end;
      procedure NoRet(N: Integer); begin end;
      function TFoo.Mk(const S: string): TInner; begin Result := nil; end;
      function TBox<T>.Get(I: Integer): T; begin end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'uAmb1.pas'), '''
      unit uAmb1;

      interface

      type
        TAmb = class
        public
          procedure Bar;
        end;

      function MkAmb(N: Integer): TAmb;

      implementation

      procedure TAmb.Bar; begin end;
      function MkAmb(N: Integer): TAmb; begin Result := nil; end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'uAmb2.pas'), '''
      unit uAmb2;

      interface

      type
        TAmb = class
        public
          procedure Bar;
        end;

      implementation

      procedure TAmb.Bar; begin end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'uUse.pas'), '''
      unit uUse;

      interface

      uses uDefs, uAmb1, uAmb2;

      type
        TOwner = class
        public
          FList: TObject;
          procedure FieldHead;
        end;

      procedure Run;
      procedure Traps;
      procedure Results;
      procedure Shadow;

      implementation

      procedure TOwner.FieldHead;
      begin
        var L := GList.Create;
        L.Add(1); // N8
      end;

      procedure Run;
      var
        D: TFoo;
      begin
        D := nil;
        D.Bar; // C1
        begin
          var X := TFoo.Create;
          X.Bar; // R1
        end;
        begin
          var X := TFoo.Create(1, 'a;b');
          X.Bar; // R2
        end;
        begin
          var X := TKid.Create;
          X.Bar; // R3
        end;
        begin
          var X := TFoo.Make('a');
          X.Bar; // R4
        end;
        begin
          var X := TFoo.Create;
          X.Inner.Ping; // R5
        end;
        begin
          var X := uDefs.TFoo.Create;
          X.Bar; // R6
        end;
        begin
          var X := TBox<Integer>.Create;
          X.Put; // R7
        end;
        begin
          var X := TFac.Create;
          X.Ping; // R8
          X.Bar; // R8N
        end;
        begin
          var X :=
            TFoo.
              Create;
          X.Bar; // R9
        end;
        begin
          var X := TKid.Create;
          X.Base; // R10
        end;
        begin
          var X := TNotHere.Create;
          X.Add; // R11
        end;
      end;

      procedure Traps;
      begin
        begin
          var X := TAmb.Create;
          X.Bar; // N1
        end;
        begin
          var X := TFoo.Create as IThing;
          X.Bar; // N2
        end;
        begin
          var X := F(TFoo.Create);
          X.Bar; // N3
        end;
        for var X in GItems do
          X.Bar; // N4
        begin
          var Y := Y.Create;
          Y.Bar; // N5
        end;
        begin
          var TKid := GKid;
          var X := TKid.Create;
          X.Bar; // N6
        end;
        begin
          var X := TFac.Other;
          X.Bar; // N7
        end;
      end;

      procedure Results;
      var
        D: TFoo;
        Box: TBox<TFoo>;
      begin
        D := nil;
        Box := nil;
        begin
          var X := GetFoo(1);
          X.Bar; // S1
        end;
        begin
          var X := D.Mk('a');
          X.Ping; // S2
        end;
        begin
          var X := TFoo(D);
          X.Bar; // S3
        end;
        begin
          var X := GetFoo(1);
          var Y := X.Mk('a');
          Y.Ping; // S4
        end;
        begin
          var X := Over(1);
          X.Bar; // N9
        end;
        begin
          var X := X.Mk('a');
          X.Mk('b'); // N10
        end;
        begin
          var X := Box.Get(0);
          X.Bar; // N11
        end;
        begin
          var X := NoRet(1);
          X.Bar; // N12
        end;
        begin
          var X := MkAmb(1);
          X.Bar; // N13
        end;
      end;

      procedure Shadow;
      var
        GetFoo: TFn;
      begin
        var X := GetFoo(1);
        X.Bar; // N14
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'App.dpr'), '''
      program App;

      uses
        uDefs in 'uDefs.pas',
        uAmb1 in 'uAmb1.pas',
        uAmb2 in 'uAmb2.pas',
        uUse in 'uUse.pas';

      begin
      end.
      ''');
  var Db: string:= TPath.Combine(Work, 'App.sqlite');
  var Use: string:= TPath.Combine(Src, 'uUse.pas');
  TT4.Spawn(['index', '--project', TPath.Combine(Src, 'App.dpr'), '--db', Db], Work);
  FRec.Add('c01', TFile.Exists(Db), Db);
  for var I: Integer:= 0 to High(BINDS) do
  begin
    var R: TDLSqlResult:= CallAt(Db, Work, Use, BINDS[I].Marker, BINDS[I].Name);
    FRec.Add(Format('c%.2d', [2 + I]), (R.RowCount = 1) and SameText(R.Cell(0, 'tq'), BINDS[I].Target),
      Format('%s rows=%d tq=%s', [BINDS[I].Marker, R.RowCount, (if R.RowCount > 0 then R.Cell(0, 'tq') else '')]));
  end;
  FRec.Add('c17', UnboundWith(CallAt(Db, Work, Use, 'N2', 'Bar'), 'IThing'), 'N2');
  FRec.Add('c18', UnboundWith(CallAt(Db, Work, Use, 'R11', 'Add'), 'TNotHere'), 'R11');
  FRec.Add('c19', UnboundWith(CallAt(Db, Work, Use, 'R8N', 'Bar'), 'TInner'), 'R8N');
  var N1: TDLSqlResult:= CallAt(Db, Work, Use, 'N1', 'Bar');
  FRec.Add('c20', (N1.RowCount = 1) and SameText(N1.Cell(0, 'tq'), 'uAmb2.TAmb.Bar'), 'N1');
  for var I: Integer:= 0 to High(TRAPS) do
    FRec.Add(Format('c%.2d', [21 + I]), UnboundWith(CallAt(Db, Work, Use, TRAPS[I].Marker, TRAPS[I].Name), TRAPS[I].Rtt), TRAPS[I].Marker);  // dl:ok large-magic-number@ca4a, magic-literal@ca4a -- REVIEWED 2026-12-07 DTEST5A runner expected value (re-stamped 2026-12-21 INT22C: TRAPS[I].Rtt)
end;

procedure TDLT5as4InlineVarCtorBindTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as4InlineVarCtorBindTest.Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as4InlineVarCtorBindTest);

end.
