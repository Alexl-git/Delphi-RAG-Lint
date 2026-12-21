unit DLT.T5as4.DocReturnsNestedScope;

/// <summary>Twin of run_doc_returns_nested_scope.ps1: the `Observed:` text of a documented routine's returns names what that routine returns, never what its NESTED routines return.</summary>
/// <remarks>Fixture nested.pas: Outer returns OuterValue; six nested routines (plain, in sequence, one inside another, a case/try body, a forward-declared one, and one that accumulates into Result) each return a distinctive Nested* token. 8 runner checks -> 8 tests, 1:1: seven leak checks plus the control that OuterValue IS still reported (else the mask swallowed the whole body and the leak checks pass vacuously). The engine runs in-process (`document` without --apply). Category t5as4.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: the unit is outside the lane index
  DLT.T2c4.Common;

type
  /// <summary>run_doc_returns_nested_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as4')]
  TDLT5as4DocReturnsNestedScopeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture and renders the documentation of Outer once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('NestedInt does not appear', 'c1')]
    [TestCase('NestedBool does not appear', 'c2')]
    [TestCase('NestedPtr does not appear', 'c3')]
    [TestCase('NestedDeep does not appear', 'c4')]
    [TestCase('NestedCase does not appear', 'c5')]
    [TestCase('NestedFwd does not appear', 'c6')]
    [TestCase('NestedAccum does not appear', 'c7')]
    [TestCase('OuterValue IS reported (control)', 'c8')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir;

const
  LEAKS: array[1..7] of string = ('NestedInt', 'NestedBool', 'NestedPtr', 'NestedDeep', 'NestedCase', 'NestedFwd', 'NestedAccum');

procedure TDLT5as4DocReturnsNestedScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Work: string:= TDLWorkDir.New('t5nested');
  var Src: string:= TPath.Combine(Work, 'src');
  TDirectory.CreateDirectory(Src);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'nested.pas'), '''
      unit nested;

      interface

      function Outer(const ASeed: string): string;

      implementation

      function Outer(const ASeed: string): string;
      var
        LTemp: Integer;

        function InnerInt: Integer;
        begin
          Result := NestedInt;
        end;

        function InnerBool: Boolean;
        begin
          Result := NestedBool;
        end;

        function InnerWithNested: Pointer;

          function DeepOne: Pointer;
          begin
            Result := NestedDeep;
          end;

        begin
          Result := NestedPtr;
          if DeepOne = nil then
            Result := NestedPtr;
        end;

        function InnerCase(const AK: Integer): string;
        begin
          case AK of
            0: Result := NestedCase;
          else
            Result := NestedCase;
          end;
          try
            Result := NestedCase;
          finally
            LTemp := 0;
          end;
        end;

        function InnerForward: string; forward;

        function InnerForward: string;
        begin
          Result := NestedFwd;
        end;

        function InnerAccum(const S: string): string;
        var
          j: Integer;
        begin
          Result := NestedAccum;
          for j := 1 to Length(S) do
            Result := Result + S[j];
        end;

      begin
        LTemp := InnerInt + Length(InnerAccum(ASeed));
        if InnerBool then
          Result := OuterValue
        else
          Result := OuterValue;
      end;

      end.
      ''');
  var Db: string:= TPath.Combine(Work, 'nested.sqlite');
  TDLEngine.Run(['index', Src, '--db', Db, '--quiet'], Work);
  var R: TDLRunResult:= TDLEngine.Run(['document', '--qname', 'nested.Outer', '--db', Db], Work);
  var Ret: string:= '';
  for var L: string in (R.StdOut + R.StdErr).Replace(#13, '').Split([#10]) do
    if TRegEx.IsMatch(L, '<returns>', [roIgnoreCase]) then
      Ret:= Ret + (if Ret = '' then '' else ' ') + L;
  for var I: Integer:= 1 to High(LEAKS) do
    FRec.Add('c' + IntToStr(I), not TRegEx.IsMatch(Ret, LEAKS[I], [roIgnoreCase]), Ret);
  FRec.Add('c8', TRegEx.IsMatch(Ret, 'OuterValue', [roIgnoreCase]), Ret);
end;

procedure TDLT5as4DocReturnsNestedScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as4DocReturnsNestedScopeTest.Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as4DocReturnsNestedScopeTest);

end.
