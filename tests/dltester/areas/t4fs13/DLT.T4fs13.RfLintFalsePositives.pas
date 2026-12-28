unit DLT.T4fs13.RfLintFalsePositives;

/// <summary>Twin of run_rf_lint_false_positives.ps1 (wave 148 lane RF): lint-rule false positives. Each section drives the engine on a small fixture and asserts both the fixed false positive (the finding is gone) and a positive control (the genuine shape still fires): for-bound-modified-in-body, concat-in-loop, compiler-magic-comments (message + abstract-stub idiom), shared-marker-legacy-shape, unsafe-typecast-without-is, nonminimal-bool, and (library DB) unused-unit-in-uses for an inline property accessor unit.</summary>
/// <remarks>Twin of run_rf_lint_false_positives.ps1; 24 checks as the runner (1:1, same labels; 3a/3b are the runner's SKIP arm without the platform library: the twin Assert.Pass-es them the same way). The runner's -LibraryDb is a scratch COPY of the platform library DB (DLT.T3s5b.Common TT3s5bLib, one copy per process, never the real file). Every engine call is spawned (private engine). Category t4fs13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rf_lint_false_positives.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs13')]
  TDLT4fs13RfLintFalsePositivesTest = class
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
    procedure T1S13RfCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s5b.Common,
  DLT.T4f.Common;

const
  Id1a = '1a with-body that never names the loop var: no finding (line 8)';
  Id1b = '1b POSITIVE CONTROL: assignment to the loop var inside a with still fires (line 19)';
  Id2a = '2a inferred Double sum: no finding (line 12)';
  Id2b = '2b inferred Integer sum: no finding (line 13)';
  Id2c = '2c inferred negative Integer sum: no finding (line 14)';
  Id2d = '2d POSITIVE CONTROL: inferred string accumulation still fires (line 15)';
  Id4a = '4a POSITIVE CONTROL: raise ENotImplemented (line 6) and TODO comment (line 10) both fire';
  Id4b = '4b message names the raise form, not only a comment';
  Id4c = '4c POSITIVE CONTROL: raise ENotImplemented in a NON-virtual method (line 15) still fires';
  Id4d = '4d raise ENotImplemented in a virtual method (line 19) is exempt';
  Id4e = '4e raise ENotImplemented in a virtual method with a result (line 23) is exempt';
  Id4f = '4f raise ENotImplemented in an override method (line 27) is exempt';
  Id5a = '5a POSITIVE CONTROL: legacy shape (line 4) fires';
  Id5b = '5b multi-word prose after the tag (line 6) does not fire';
  Id5c = '5c tag-first marker (line 1, 5) does not fire';
  Id5d = '5d prose "A, B for details" (line 7) does not fire';
  Id6a = '6a TcxButton(Sender) fires (line 6)';
  Id6b = '6b TfrmMain(Sender) fires (line 7)';
  Id6c = '6c Trim / TryFoo are not casts (lines 8, 9)';
  Id6d = '6d same-type cast TcxGrid(G) does not fire (line 10)';
  Id7a = '7a POSITIVE CONTROL: not (A in S) fires (line 6)';
  Id7b = '7b message says "not in"';
  Line4d = 19;
  Line4e = 23;
  Line4f = 27;
  Id3a = '3a FireDAC.Stan.Param (inline AsInteger setter) is NOT reported';
  Id3b = '3b POSITIVE CONTROL: unused System.IniFiles IS reported';

  Src1 = '''
    unit forwith;
    interface
    implementation
    procedure NoHit(Mgr: TObject);
    var
      i: Integer;
    begin
      for i := Mgr.Count - 1 downto 0 do
      begin
        with Mgr.Styles[i].PrinterPage do
        begin
          PageFooter.Clear;
        end;
      end;
    end;
    procedure Hit(Mgr: TObject);
    var
      i: Integer;
    begin
      for i := 0 to 9 do
      begin
        with Mgr do
          i := 5;
      end;
    end;
    end.
    ''';
  Src2 = '''
    unit concat;
    interface
    implementation
    procedure P(Items: TObject);
    begin
      var Total := 0.0;
      var Cnt := 0;
      var Neg := -1;
      var Acc := '';
      for var X in Items do
      begin
        Total := Total + X.Price;
        Cnt := Cnt + X.Qty;
        Neg := Neg + X.Qty;
        Acc := Acc + X.Name;
      end;
    end;
    end.
    ''';
  Src4 = '''
    unit magic;
    interface
    implementation
    procedure Stub;
    begin
      raise ENotImplemented.CreateFmt('no %s', ['x']);
    end;
    procedure Todo;
    begin
      // TODO: finish
    end;
    end.
    ''';
  Src4b = '''
    unit magic2;
    interface
    type
      TBase = class
        procedure NonVirt;
        procedure Virt; virtual;
        function Ovr: Integer; virtual;
      end;
      TDer = class(TBase)
        function Ovr: Integer; override;
      end;
    implementation
    procedure TBase.NonVirt;
    begin
      raise ENotImplemented.Create('nonvirt');
    end;
    procedure TBase.Virt;
    begin
      raise ENotImplemented.Create('virt');
    end;
    function TBase.Ovr: Integer;
    begin
      raise ENotImplemented.Create('ovr');
    end;
    function TDer.Ovr: Integer;
    begin
      raise ENotImplemented.Create('ovr2');
    end;
    end.
    ''';
  Src5 = '''
    unit uSharedLegacy;   // dl:shared A, B // note
    interface
    const
      Legacy = 1;   // note // dl:shared A
      Good1  = 3;   // dl:shared A, B // note
      Prose2 = 5;   // see // dl:shared below for details
      Prose3 = 6;   // see // dl:shared A, B for details
    implementation
    end.
    ''';
  Src6 = '''
    unit tc;
    interface
    implementation
    procedure Handle(Sender: TObject; G: TcxGrid);
    begin
      TcxButton(Sender).Caption := 'a';
      TfrmMain(Sender).Caption := 'b';
      Trim(Sender);
      TryFoo(Sender);
      TcxGrid(G).Name := 'c';
    end;
    end.
    ''';
  Src7 = '''
    unit nmb;
    interface
    implementation
    function F(A: Integer; S: TIntSet): Boolean;
    begin
      Result := not (A in S);
      if A not in S then Halt;
    end;
    end.
    ''';
  Src3 = '''
    unit uu;

    interface

    uses
      FireDAC.Comp.Client, FireDAC.Stan.Param, System.IniFiles;

    procedure SetIt(Q: TFDQuery);

    implementation

    procedure SetIt(Q: TFDQuery);
    begin
      Q.ParamByName('A').AsInteger := 5;
    end;

    end.
    ''';

type
  /// The runner's Hits: the line numbers of the findings of one rule, plus the raw output.
  THits = record
    Lines: TArray<Integer>;
    Out: string;
    function Has(pLine: Integer): Boolean;
  end;

function THits.Has(pLine: Integer): Boolean;
begin
  Result:= False;
  for var L: Integer in Lines do
    if L = pLine then
      Exit(True);
end;

function JoinHits(const pH: THits): string;
begin
  Result:= 'hits=';
  for var L: Integer in pH.Lines do
    Result:= Result + IntToStr(L) + ',';
end;

function GetHits(pFx: TC4Fx; const pName, pText, pRule: string): THits;
begin
  pFx.Put(pName, pText);
  Result.Out:= TDLProcess.Run(TT3.Exe, ['lint', pFx.P(pName), '--enable', pRule], pFx.Work).Both;
  Result.Lines:= nil;
  for var M: TMatch in TRegEx.Matches(Result.Out, '^.*?:(\d+):\d+\s+\[\w+\]\s+' + TRegEx.Escape(pRule) + ':', [roMultiLine]) do
    Result.Lines:= Result.Lines + [StrToInt(M.Groups[1].Value)];
end;

procedure TDLT4fs13RfLintFalsePositivesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs13-rffp');
  try
    var H: THits:= GetHits(Fx, 'forwith.pas', Src1, 'for-bound-modified-in-body');
    FRec.Add(Id1a, not H.Has(8), JoinHits(H));  // dl:ok magic-literal@cc10 -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
    FRec.Add(Id1b, H.Has(20), JoinHits(H));  // dl:ok magic-literal@6c82 -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity

    H:= GetHits(Fx, 'concat.pas', Src2, 'concat-in-loop');
    FRec.Add(Id2a, not H.Has(12), JoinHits(H));  // dl:ok magic-literal@7ca1 -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
    FRec.Add(Id2b, not H.Has(13), JoinHits(H));  // dl:ok magic-literal@e9fe -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
    FRec.Add(Id2c, not H.Has(14), JoinHits(H));  // dl:ok magic-literal@040b -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
    FRec.Add(Id2d, H.Has(15), JoinHits(H));  // dl:ok magic-literal@7476 -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity

    H:= GetHits(Fx, 'magic.pas', Src4, 'compiler-magic-comments');
    FRec.Add(Id4a, H.Has(6) and H.Has(10), JoinHits(H));  // dl:ok magic-literal@67aa -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
    FRec.Add(Id4b, TRegEx.IsMatch(H.Out, 'raise ENotImplemented'));
    H:= GetHits(Fx, 'magic2.pas', Src4b, 'compiler-magic-comments');
    FRec.Add(Id4c, H.Has(15), JoinHits(H));  // dl:ok magic-literal@5291 -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
    FRec.Add(Id4d, not H.Has(Line4d), JoinHits(H));
    FRec.Add(Id4e, not H.Has(Line4e), JoinHits(H));
    FRec.Add(Id4f, not H.Has(Line4f), JoinHits(H));

    H:= GetHits(Fx, 'shared.pas', Src5, 'shared-marker-legacy-shape');
    FRec.Add(Id5a, H.Has(4), JoinHits(H));  // dl:ok magic-literal@cb8c -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
    FRec.Add(Id5b, not H.Has(6), JoinHits(H));  // dl:ok magic-literal@b7da -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
    FRec.Add(Id5c, not H.Has(1) and not H.Has(5), JoinHits(H));  // dl:ok magic-literal@b483 -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
    FRec.Add(Id5d, not H.Has(7), JoinHits(H));  // dl:ok magic-literal@28a7 -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity

    H:= GetHits(Fx, 'tc.pas', Src6, 'unsafe-typecast-without-is');
    FRec.Add(Id6a, H.Has(6), JoinHits(H));  // dl:ok magic-literal@fc30 -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
    FRec.Add(Id6b, H.Has(7), JoinHits(H));  // dl:ok magic-literal@cbe3 -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
    FRec.Add(Id6c, not H.Has(8) and not H.Has(9), JoinHits(H));  // dl:ok magic-literal@9419 -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
    FRec.Add(Id6d, not H.Has(10), JoinHits(H));  // dl:ok magic-literal@b0f8 -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity

    H:= GetHits(Fx, 'nmb.pas', Src7, 'nonminimal-bool');
    FRec.Add(Id7a, H.Has(6), JoinHits(H));  // dl:ok magic-literal@35db -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
    FRec.Add(Id7b, TRegEx.IsMatch(H.Out, 'A not in S'));

    if TT3s5bLib.Available then
    begin
      TDirectory.CreateDirectory(Fx.P('uu'));
      Fx.Put('uu\uu.pas', Src3);
      var Db: string:= TT4fDb.Guard(Fx.P('uu.sqlite'));
      TDLProcess.Run(TT3.Exe, ['index', Fx.P('uu'), '--db', Db], Fx.Work);
      var Out3: string:= TDLProcess.Run(TT3.Exe, ['lint-all', '--db', Db, '--library-db', TT3s5bLib.Path, '--enable', 'unused-unit-in-uses'], Fx.Work).Both;
      FRec.Add(Id3a, not Out3.Contains('Unit ''FireDAC.Stan.Param'''));
      FRec.Add(Id3b, Out3.Contains('Unit ''System.IniFiles'''));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs13RfLintFalsePositivesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs13RfLintFalsePositivesTest.T1S13RfCheck(const pId: string);
begin
  if ((pId = Id3a) or (pId = Id3b)) and not TT3s5bLib.Available then
  begin
    Assert.Pass('SKIP: library DB absent: ' + TT3s5bLib.Source);
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S13RfCheck', [Id1a, Id1b, Id2a, Id2b, Id2c, Id2d, Id4a, Id4b, Id4c, Id4d, Id4e, Id4f, Id5a, Id5b, Id5c, Id5d, Id6a, Id6b, Id6c, Id6d, Id7a, Id7b, Id3a, Id3b]);
  TDUnitX.RegisterTestFixture(TDLT4fs13RfLintFalsePositivesTest);

end.
