unit DLT.V290lintspeed29b.ShardFile;

/// <summary>2.9 LINTSPEED29-B: what a scan process of lint-all --jobs writes is what the parent reads. Every field of every record is
/// filled by RTTI, so a field that somebody adds to TLintFinding and forgets in DRagLint.Lint.ScanShard makes this red.</summary>
/// <remarks>Category v290lintspeed29b.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Round trips of the plan and the result file.</summary>
  [TestFixture]
  [Category('v290lintspeed29b')]
  TDLTV290lintspeed29bShardFileTest = class
  public
    /// <summary>A result with every field set comes back the same.</summary>
    [Test] procedure EveryFieldOfAResultComesBack;
    /// <summary>A plan with every field set comes back the same.</summary>
    [Test] procedure EveryFieldOfAPlanComesBack;
    /// <summary>A result is refused at every length near its end and at a hundred lengths before.</summary>
    [Test] procedure AResultThatIsCutShortIsRefused;
    /// <summary>The longest file is handed out first; files of one length keep their order; a missing file is last.</summary>
    [Test] procedure TheLongestFileIsFirst;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Rtti,
  System.SysUtils,
  System.TypInfo,
  DLT.WorkDir,
  DRagLint.Lint.ScanShard;

type
  { Fills a value of any plain type with values that are not its default, and writes it down as text. }
  TFields = class
  strict private
    FContext: TRttiContext;
    FCount  : Integer;
    function Filled(AType: TRttiType): TValue;
    procedure Put(const AValue: TValue; const AText: TStringBuilder);
  public
    function Fill<T>: T;
    function Text<T>(const AValue: T): string;
    property Count: Integer read FCount;
  end;

const
  ELEMENTS   = 2;
  MIN_FIELDS = 40; { the fill has gone through the records, not past them }
  LAST_BYTES = 24; { more than the end mark and the last value }
  LENGTHS_TRIED = 100;

function TFields.Filled(AType: TRttiType): TValue;
begin
  Inc(FCount);
  case AType.TypeKind of
    tkInteger    : Result:= TValue.FromOrdinal(AType.Handle, FCount);
    tkInt64      : Result:= TValue.From<Int64>(Int64(FCount) shl 33);
    tkEnumeration: Result:= TValue.FromOrdinal(AType.Handle, AType.AsOrdinal.MaxValue);
    tkFloat      : Result:= TValue.From<Double>(FCount + 0.25).Cast(AType.Handle);
    { a message can quote half a surrogate pair, a line end and a character outside ANSI }
    tkUString    : Result:= TValue.From<string>(Format('text %d', [FCount]) + #$D83D' '#$0416#13#10#9);
    tkDynArray   :
      begin
        var Items: TArray<TValue>:= nil;
        for var I: Integer:= 1 to ELEMENTS do Items:= Items + [Filled(TRttiDynamicArrayType(AType).ElementType)];
        Result:= TValue.FromArray(AType.Handle, Items);
      end;
    tkArray      :
      begin
        TValue.Make(nil, AType.Handle, Result);
        for var I: Integer:= 0 to Result.GetArrayLength - 1 do Result.SetArrayElement(I, Filled(TRttiArrayType(AType).ElementType));
      end;
    tkRecord, tkMRecord:
      begin
        TValue.Make(nil, AType.Handle, Result);
        for var Field: TRttiField in AType.GetFields do Field.SetValue(Result.GetReferenceToRawData, Filled(Field.FieldType));
      end;
  else
    raise ENotSupportedException.CreateFmt('%s: the test cannot fill this type', [AType.QualifiedName]);
  end;
end;

procedure TFields.Put(const AValue: TValue; const AText: TStringBuilder);
begin
  case AValue.Kind of
    tkDynArray, tkArray:
      for var I: Integer:= 0 to AValue.GetArrayLength - 1 do
      begin
        AText.Append('[').Append(I).Append(']');
        Put(AValue.GetArrayElement(I), AText);
      end;
    tkRecord, tkMRecord:
      for var Field: TRttiField in FContext.GetType(AValue.TypeInfo).GetFields do
      begin
        AText.Append(Field.Name).Append('=');
        Put(Field.GetValue(AValue.GetReferenceToRawData), AText);
        AText.Append(';');
      end;
  else
    AText.Append(AValue.ToString);
  end;
end;

function TFields.Fill<T>: T;
begin
  Result:= Filled(FContext.GetType(TypeInfo(T))).AsType<T>;
end;

function TFields.Text<T>(const AValue: T): string;
begin
  var Builder: TStringBuilder:= TStringBuilder.Create;
  try
    Put(TValue.From<T>(AValue), Builder);
    Result:= Builder.ToString;
  finally
    Builder.Free;
  end;
end;

procedure WriteResult(const APath: string; const AResult: TShardResult);
begin
  var Writer: TShardWriter:= TShardWriter.Create(APath);
  try
    for var Item: TShardFile in AResult.Phases do Writer.AddPhase(Item);
    for var Item: TShardFile in AResult.Files do Writer.Add(Item);
    for var Item: TShardFile in AResult.Docs do Writer.AddDoc(Item);
    Writer.Finish(AResult.Totals);
  finally
    Writer.Free;
  end;
end;

procedure TDLTV290lintspeed29bShardFileTest.EveryFieldOfAResultComesBack;
begin
  var Fields: TFields:= TFields.Create;
  var Dir: string:= TDLWorkDir.New('v290lintspeed29b');
  try
    var Want: TShardResult:= Fields.Fill<TShardResult>;
    Want.Totals.Files:= ELEMENTS; { the writer counts them }
    Want.Totals.Docs := ELEMENTS;
    Want.Totals.Phases:= ELEMENTS;
    WriteResult(TPath.Combine(Dir, 'r.bin'), Want);
    var Got: TShardResult:= ReadShardResult(TPath.Combine(Dir, 'r.bin'));
    Assert.IsTrue(Fields.Count > MIN_FIELDS, 'filled fields: ' + IntToStr(Fields.Count));
    Assert.AreEqual(Fields.Text<TShardResult>(Want), Fields.Text<TShardResult>(Got));
  finally
    TDLWorkDir.Drop(Dir);
    Fields.Free;
  end;
end;

procedure TDLTV290lintspeed29bShardFileTest.EveryFieldOfAPlanComesBack;
begin
  var Fields: TFields:= TFields.Create;
  var Dir: string:= TDLWorkDir.New('v290lintspeed29b');
  try
    var Want: TScanPlan:= Fields.Fill<TScanPlan>;
    WriteScanPlan(TPath.Combine(Dir, 'p.bin'), Want);
    Assert.AreEqual(Fields.Text<TScanPlan>(Want), Fields.Text<TScanPlan>(ReadScanPlan(TPath.Combine(Dir, 'p.bin'))));
  finally
    TDLWorkDir.Drop(Dir);
    Fields.Free;
  end;
end;

procedure TDLTV290lintspeed29bShardFileTest.AResultThatIsCutShortIsRefused;
begin
  var Fields: TFields:= TFields.Create;
  var Dir: string:= TDLWorkDir.New('v290lintspeed29b');
  try
    var Whole: string:= TPath.Combine(Dir, 'r.bin');
    WriteResult(Whole, Fields.Fill<TShardResult>);
    var Bytes: TBytes:= TFile.ReadAllBytes(Whole);
    var Accepted: Integer:= 0;
    var Tried: Integer:= 0;
    for var Len: Integer:= 0 to Length(Bytes) - 1 do
    begin
      { every length near the end, where the end mark is, and some before }
      if (Len < Length(Bytes) - LAST_BYTES) and (Len mod (Length(Bytes) div LENGTHS_TRIED + 1) <> 0) then Continue;
      Inc(Tried);
      TFile.WriteAllBytes(TPath.Combine(Dir, 'cut.bin'), Copy(Bytes, 0, Len));
      try
        ReadShardResult(TPath.Combine(Dir, 'cut.bin'));
        Inc(Accepted);
      except
        on EScanShard do ;
      end;
    end;
    Assert.IsTrue(Tried > LAST_BYTES, 'lengths tried: ' + IntToStr(Tried));
    Assert.AreEqual(0, Accepted, 'accepted results that were cut short');
  finally
    TDLWorkDir.Drop(Dir);
    Fields.Free;
  end;
end;

procedure TDLTV290lintspeed29bShardFileTest.TheLongestFileIsFirst;
const
  LENGTHS: array[0..3] of Integer = (10, 30, 10, 20);
begin
  var Dir: string:= TDLWorkDir.New('v290lintspeed29b');
  try
    var Paths: TArray<string>:= [TPath.Combine(Dir, 'gone')];
    for var I: Integer:= 0 to High(LENGTHS) do
    begin
      Paths:= Paths + [TPath.Combine(Dir, IntToStr(I))];
      TFile.WriteAllText(Paths[I + 1], StringOfChar('x', LENGTHS[I]));
    end;
    var Said: string:= '';
    for var Index: Integer in LongestFirst(Paths) do Said:= Said + IntToStr(Index) + ' ';
    Assert.AreEqual('2 4 1 3 0 ', Said);
  finally
    TDLWorkDir.Drop(Dir);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV290lintspeed29bShardFileTest);

end.
