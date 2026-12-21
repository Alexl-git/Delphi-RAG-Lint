unit DLT.T5as4.DocUnmarkedBlock;

/// <summary>Twin of run_doc_unmarked_block_byte_identical.ps1: a hand-written (unmarked) doc tag survives `document --apply` BYTE-IDENTICAL, in order, and `document --strip --apply` restores the original lines.</summary>
/// <remarks>Fixture unmarked.pas is written by the twin (two hand-written blocks, Handed and the BASICSF shape CopyRecords, plus a mined raise and facts fence that force the repair path). 32 runner checks -> 32 tests, 1:1 (ids c01..c32; the runner's per-line checks are c06..c15 hand lines and c17..c25 BASICSF lines). The engine runs in-process. Category t5as4.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: the unit is outside the lane index
  DLT.T2c4.Common;

type
  /// <summary>run_doc_unmarked_block_byte_identical.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as4')]
  TDLT5as4DocUnmarkedBlockTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixture and runs apply, re-apply and strip once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('index exits 0', 'c01')]
    [TestCase('document --apply exits 0', 'c02')]
    [TestCase('CONTROL: the engine ADDED its mined exception cref EOther (repair path ran)', 'c03')]
    [TestCase('CONTROL: the engine ADDED a facts fence', 'c04')]
    [TestCase('CONTROL: the file changed at all', 'c05')]
    [TestCase('hand-written line 1 survives EXACTLY', 'c06')]
    [TestCase('hand-written line 2 survives EXACTLY', 'c07')]
    [TestCase('hand-written line 3 survives EXACTLY', 'c08')]
    [TestCase('hand-written line 4 survives EXACTLY', 'c09')]
    [TestCase('hand-written line 5 survives EXACTLY', 'c10')]
    [TestCase('hand-written line 6 survives EXACTLY', 'c11')]
    [TestCase('hand-written line 7 survives EXACTLY', 'c12')]
    [TestCase('hand-written line 8 survives EXACTLY', 'c13')]
    [TestCase('hand-written line 9 survives EXACTLY', 'c14')]
    [TestCase('hand-written line 10 survives EXACTLY', 'c15')]
    [TestCase('hand-written lines keep their original relative order', 'c16')]
    [TestCase('BASICSF shape: line 1 survives EXACTLY', 'c17')]
    [TestCase('BASICSF shape: line 2 survives EXACTLY', 'c18')]
    [TestCase('BASICSF shape: line 3 survives EXACTLY', 'c19')]
    [TestCase('BASICSF shape: line 4 survives EXACTLY', 'c20')]
    [TestCase('BASICSF shape: line 5 survives EXACTLY', 'c21')]
    [TestCase('BASICSF shape: line 6 survives EXACTLY', 'c22')]
    [TestCase('BASICSF shape: line 7 survives EXACTLY', 'c23')]
    [TestCase('BASICSF shape: line 8 survives EXACTLY', 'c24')]
    [TestCase('BASICSF shape: line 9 survives EXACTLY', 'c25')]
    [TestCase('BASICSF shape: the re-raise is documented as cref="Exception", not "E"', 'c26')]
    [TestCase('the authors spelling param name Count is NOT re-spelled to COunt', 'c27')]
    [TestCase('no hand-written tag gained an engine marker', 'c28')]
    [TestCase('IDEMPOTENT: reindex + a second --apply is byte-identical', 'c29')]
    [TestCase('document --strip --apply exits 0', 'c30')]
    [TestCase('INVERSE: strip(apply(original)) holds exactly the original lines (order aside)', 'c31')]
    [TestCase('INVERSE: the canonical-order block is restored byte-identical AND in order', 'c32')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.FX,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  HAND: array[0..9] of string = (
    '/// <summary>function Handed',
    '///   Copy records from source to destination.   Handles different',
    '///     field order between the two datasets.</summary>',
    '/// <param name="Source">(TDataSet)  the source</param>',
    '/// <param name="Destination">(TDataSet)',
    '///     the destination</param>',
    '/// <param name="Count">(integer)</param>',
    '/// <returns>Returns  the number of records copied.</returns>',
    '/// <exception cref="EConvertError">When   a field cannot be converted.</exception>',
    '/// <seealso cref="Other" />');
  BASICSF: array[0..8] of string = (
    '/// <summary>procedure CopyRecords',
    '/// Copy records from source to destination. Handles different fieldorder between the two datasets.',
    '/// </summary>',
    '/// <returns> Returns the number of records copied.',
    '/// </returns>',
    '/// <param name="Source"> (TDataSet) </param>',
    '/// <param name="Destination"> (TDataSet) </param>',
    '/// <param name="Count"> (integer) </param>',
    '/// <param name="IgnoreErrors"> (boolean) </param>');

/// <summary>Joins pLines with LF.</summary>
function JoinLf(const pLines: array of string): string;
begin
  Result:= '';
  for var L: string in pLines do
    Result:= Result + (if Result = '' then '' else #10) + L;
end;

/// <summary>Test-OrderedExactLines: pNeedles occur in pHay as an ordered, exact (case-sensitive) subsequence.</summary>
function OrderedExact(const pHay: TArray<string>; const pNeedles: array of string): Boolean;
begin
  var K: Integer:= 0;
  for var H: string in pHay do
    if (K <= High(pNeedles)) and (H = pNeedles[K]) then
      Inc(K);
  Result:= K = Length(pNeedles);
end;

/// <summary>True when some line of pLines equals pLine exactly.</summary>
function HasLine(const pLines: TArray<string>; const pLine: string): Boolean;
begin
  Result:= False;
  for var L: string in pLines do
    if L = pLine then
      Exit(True);
end;

/// <summary>The lines sorted ordinally and joined with LF.</summary>
function SortedJoin(const pLines: TArray<string>): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    L.AddRange(pLines);
    L.Sort(TStringComparer.Ordinal);
    Result:= JoinLf(L.ToArray);
  finally
    L.Free;
  end;
end;

procedure TDLT5as4DocUnmarkedBlockTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Work: string:= TDLWorkDir.New('t5unmarked');
  var Src: string:= TPath.Combine(Work, 'src');
  TDirectory.CreateDirectory(Src);
  var Target: string:= TPath.Combine(Src, 'unmarked.pas');
  var Db: string:= TPath.Combine(Work, 'u.sqlite');
  var Original: string:= '''
      unit unmarked;

      interface

      uses
        System.SysUtils;

      @@HAND@@
      function Handed(Source, Destination: string; COunt: Integer): Integer;

      @@BASICSF@@
      function CopyRecords(Source, Destination: string; COunt: integer; IgnoreErrors: boolean): integer;

      procedure Other;

      implementation

      function Handed(Source, Destination: string; COunt: Integer): Integer;
      begin
        Result := 0;
        if Source = '' then
          raise EOther.Create('no source');
        Result := COunt;
      end;

      function CopyRecords(Source, Destination: string; COunt: integer; IgnoreErrors: boolean): integer;
      begin
        Result := 0;
        try
          Result := COunt;
        except
          on E: Exception do
          begin
            if IgnoreErrors then
              Result := -1
            else
              raise E;
          end;
        end;
      end;

      procedure Other;
      begin
      end;

      end.
      ''';
  Original:= Original.Replace('@@HAND@@', JoinLf(HAND)).Replace('@@BASICSF@@', JoinLf(BASICSF));
  TDLWorkDir.WriteAsciiCrlf(Target, Original);
  var Md5Orig: string:= TD1.Md5(Target);
  FRec.Add('c01', TFX.Index(Src, Db, Work).ExitCode = 0);
  FRec.Add('c02', TFX.Document(['document', '--unit', Target, '--db', Db, '--apply'], Work).ExitCode = 0);
  var Md5First: string:= TD1.Md5(Target);
  var Text: string:= TD1.Get(Target);
  var Lines: TArray<string>:= TFile.ReadAllLines(Target, TEncoding.ANSI);
  FRec.Add('c03', TD1.M(Text, '<exception cref="EOther"><!-- drag-lint:auto exc -->no source</exception>'), Text);
  FRec.Add('c04', TD1.M(Text, '<!-- drag-lint:auto BEGIN -->'), Text);
  FRec.Add('c05', Md5First <> Md5Orig);
  for var I: Integer:= 0 to High(HAND) do
    FRec.Add(Format('c%.2d', [6 + I]), HasLine(Lines, HAND[I]), HAND[I]);  // dl:ok magic-literal@78c6 -- REVIEWED 2026-12-07 DTEST5A fixture literal mirrored from runner
  FRec.Add('c16', OrderedExact(Lines, HAND));
  for var I: Integer:= 0 to High(BASICSF) do
    FRec.Add(Format('c%.2d', [17 + I]), HasLine(Lines, BASICSF[I]), BASICSF[I]);  // dl:ok large-magic-number@0349, magic-literal@0349 -- REVIEWED 2026-12-07 DTEST5A fixture literal mirrored from runner
  FRec.Add('c26', TD1.M(Text, '<exception cref="Exception"><!-- drag-lint:auto -->') and not TD1.M(Text, '<exception cref="E">'), Text);
  FRec.Add('c27', not TD1.MC(Text, '<param name="COunt">\(integer\)'), Text);
  FRec.Add('c28', not TD1.M(Text, '<param name="Count"><!--'), Text);
  TFX.Index(Src, Db, Work);
  TFX.Document(['document', '--unit', Target, '--db', Db, '--apply'], Work);
  FRec.Add('c29', TD1.Md5(Target) = Md5First, 'first=' + Md5First + ' second=' + TD1.Md5(Target));
  FRec.Add('c30', TFX.Document(['document', '--unit', Target, '--db', Db, '--strip', '--apply'], Work).ExitCode = 0);
  var Stripped: TArray<string>:= TFile.ReadAllLines(Target, TEncoding.ANSI);
  FRec.Add('c31', SortedJoin(Original.Replace(#13#10, #10).Split([#10])) = SortedJoin(Stripped));
  var Ix: Integer:= -1;
  for var I: Integer:= 0 to High(Stripped) do
    if TD1.MC(Stripped[I], '^function Handed\(') then
    begin
      Ix:= I;
      Break;
    end;
  var Blk: string:= '';
  var J: Integer:= Ix - 1;
  while (Ix >= 0) and (J >= 0) and TD1.M(Stripped[J], '^\s*///') do
  begin
    Blk:= Stripped[J] + (if Blk = '' then '' else #10 + Blk);
    Dec(J);
  end;
  FRec.Add('c32', Blk = JoinLf(HAND), Blk);
end;

procedure TDLT5as4DocUnmarkedBlockTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as4DocUnmarkedBlockTest.Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as4DocUnmarkedBlockTest);

end.
