unit DLT.T4fs15.SelfFieldRefs;

/// <summary>Twin of run_self_field_refs.ps1 (Batch E / Task 4, ref-gap D): under deep indexing `Self.client` carries a ref for the member `client`
/// (the rhs read and the lhs write, each with its true kind), and the over-capture guard holds: a non-Self dotted access (`other.Method`, `obj.Prop`)
/// gains no read ref on its member name.</summary>
/// <remarks>Twin of run_self_field_refs.ps1. Eight checks with the runner's own conditions; the "client read row(s) are NOT on the field-declaration line"
/// arm runs only when at least one client read exists, exactly as the runner. The one-unit fixture u.pas is written ASCII with CRLF and indexed into a
/// scratch DB; the refs rows are read through the engine's sql verb. Not thread-safe. Category T4fs15.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_self_field_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs15')]
  TDLT4fs15SelfFieldRefsTest = class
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
    procedure T1S15SelfFieldCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.TwinKit;

const
  ID_INDEX = 'index exits 0';
  ID_READ1 = 'refs has >=1 read row for client';
  ID_NOTDECL = 'client read row(s) are NOT on the field-declaration line';
  ID_ONEREAD = 'the read-side Self.client (rhs) is captured as exactly ONE read';
  ID_ONEWRITE = 'the write-side Self.client (lhs) is captured as exactly ONE write';
  ID_BOTH = 'both Self.client use sites captured (2 sites, read + write)';
  ID_METHOD = 'refs has ZERO read rows for Method (non-Self access: other.Method)';
  ID_PROP = 'refs has ZERO read rows for Prop (non-Self access: obj.Prop)';
  UBody = 'unit u;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TOther = class'#13#10'  public'#13#10'    Prop: Integer;'#13#10'    procedure Method;'#13#10'  end;'#13#10#13#10 +
    '  TThing = class'#13#10'  public'#13#10'    client: TOther;'#13#10'    procedure Run(other: TOther; obj: TOther);'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10 +
    'procedure TOther.Method;'#13#10'begin'#13#10'end;'#13#10#13#10'procedure TThing.Run(other: TOther; obj: TOther);'#13#10'var'#13#10'  Y: TOther;'#13#10'begin'#13#10 +
    '  Self.client := other;'#13#10'  Y := Self.client;'#13#10'  other.Method;'#13#10'  obj.Prop := 1;'#13#10'end;'#13#10#13#10'end.'#13#10;

/// start_line of every refs row with this exact name_text and kind (SQL = is case-sensitive, as in the runner).
function RefLines(pFx: TC4Fx; const pDb, pName, pKind: string): TArray<Integer>;
begin
  Result:= nil;
  var Q: string:= 'SELECT name_text, kind, start_line, start_col FROM refs WHERE name_text = ''' + pName.Replace('''', '''''') + ''' AND kind = ''' +
    pKind.Replace('''', '''''') + ''' ORDER BY start_line';
  var Rows: TTwinRows:= TTwinKit.Sql(pFx, pDb, Q, '1000000');
  for var I: Integer:= 0 to Rows.Count - 1 do
    Result:= Result + [StrToIntDef(Rows.Rows[I][2], 0)];
end;

procedure TDLT4fs15SelfFieldRefsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs15-selffield');
  try
    var Work: string:= Fx.P('fixture');
    TDirectory.CreateDirectory(Work);
    TFile.WriteAllText(TPath.Combine(Work, 'u.pas'), UBody, TEncoding.ASCII);
    var Db: string:= TT4fDb.Guard(Fx.P('selfField.sqlite'));
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Work, '--db', Db]);
    FRec.Add(ID_INDEX, Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode) + '; ' + Idx.Both);

    var Reads: TArray<Integer>:= RefLines(Fx, Db, 'client', 'read');
    FRec.Add(ID_READ1, Length(Reads) >= 1, 'rows=' + IntToStr(Length(Reads)));
    if Length(Reads) >= 1 then
    begin
      var DeclLine: Integer:= -1;
      var Lines: TArray<string>:= UBody.Replace(#13#10, #10).Split([#10]);
      for var I: Integer:= 0 to High(Lines) do
        if TRegEx.IsMatch(Lines[I], '^\s*client:\s*TOther;', [roIgnoreCase]) then
        begin
          DeclLine:= I + 1;
          Break;
        end;
      var OnDecl: Integer:= 0;
      for var L: Integer in Reads do
        if L = DeclLine then Inc(OnDecl);
      FRec.Add(ID_NOTDECL, OnDecl = 0, 'declLine=' + IntToStr(DeclLine));
    end;
    var Writes: TArray<Integer>:= RefLines(Fx, Db, 'client', 'write');
    FRec.Add(ID_ONEREAD, Length(Reads) = 1, 'reads=' + IntToStr(Length(Reads)));
    FRec.Add(ID_ONEWRITE, Length(Writes) = 1, 'writes=' + IntToStr(Length(Writes)));
    FRec.Add(ID_BOTH, (Length(Reads) + Length(Writes)) = 2, 'reads=' + IntToStr(Length(Reads)) + ' writes=' + IntToStr(Length(Writes)));
    FRec.Add(ID_METHOD, Length(RefLines(Fx, Db, 'Method', 'read')) = 0);
    FRec.Add(ID_PROP, Length(RefLines(Fx, Db, 'Prop', 'read')) = 0);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs15SelfFieldRefsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs15SelfFieldRefsTest.T1S15SelfFieldCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S15SelfFieldCheck', [ID_INDEX, ID_READ1, ID_NOTDECL, ID_ONEREAD, ID_ONEWRITE, ID_BOTH, ID_METHOD, ID_PROP]);
  TDUnitX.RegisterTestFixture(TDLT4fs15SelfFieldRefsTest);

end.
