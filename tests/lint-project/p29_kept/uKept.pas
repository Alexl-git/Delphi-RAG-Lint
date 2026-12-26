unit uKept;

{ Faults that stand beside a shape the rules leave out: they stay reported. }

interface

uses
  LibLog;

type
  TReader = class
  private
    FReady: Boolean; // HIT referenced-never-set
    [Weak]
    FOwner: TObject; // HIT referenced-never-set
  public
    function Ready: Boolean;
    procedure Look;
  end;

  TWriter = class
  private
    FReady: Boolean;
  public
    procedure Start;
    function Done: Boolean;
  end;

  TOwnLog = class(TLog)
  public
    procedure Show;
  end;

implementation

function TReader.Ready: Boolean;
begin
  Result:= FReady and (FOwner <> nil);
end;

procedure TReader.Look;
begin
  if TFile.Exists('a') then Ready; // HIT unit-missing-from-uses
end;

procedure TWriter.Start;
begin
  FReady:= True;
end;

function TWriter.Done: Boolean;
begin
  Result:= FReady;
end;

procedure TOwnLog.Show;
var
  LFile: TFile;
  Act: TAct<Integer>;
begin
  Act:= nil;
  LFile.Name:= 'a';
end;

procedure ReadBlock(S: TStream; const Head: THead);
var
  Buf: array[0..99] of Byte;
begin
  S.Read(Buf, Head.Size); // HIT stream-read-result-ignored
  S.Read(Buf, S.Size);
end;

function Header(P: Pointer): Pointer;
begin
  Result:= Pointer(Integer(P) - SizeOf(THead)); // HIT win64-pointer-cast
end;

function Caption(AId: Integer): string;
var
  H: HMODULE;
  Buf: array[0..99] of Char;
begin
  H:= LoadLibrary('texts.dll'); // HIT handle-leak
  LoadString(H, AId, Buf, 100);
  Result:= Buf;
end;

procedure Unclipped(Wnd: HWND);
var
  Rgn: HRGN;
  DC: HDC;
begin
  Rgn:= CreateRectRgn(0, 0, 10, 10); // HIT handle-leak
  DC:= GetDCEx(Wnd, Rgn, DCX_WINDOW);
  ReleaseDC(Wnd, DC);
end;

procedure Twice;
var
  L: TStringList;
begin
  L:= TStringList.Create;
  try
    L:= TStringList.Create; // HIT create-inside-try
    L.Add('a');
  finally
    L.Free;
  end;
end;

procedure Wrapped;
var
  S: TStream;
begin
  S:= TMemoryStream.Create;
  try
    S:= TBufferedStream.Create(S);
    S.Position:= 0;
  finally
    S.Free;
  end;
end;

procedure Register(Reg: TRegistry);
begin
  Reg:= TRegistry.Create(KEY_READ);
  Reg.Access:= KEY_WRITE;
  Reg.RootKey:= HKEY_LOCAL_MACHINE;
  Reg.OpenKey('Software\Shop', True); // HIT registry-hklm-write
end;

function Texts: string;
begin
  Result:= Format('%:2d of %s and %s', [1, 'a']); // HIT format-argument-count
  Result:= Format('%:2d of %s', [1, 'a']);
end;

procedure ShowTotal(InvoiceAmount: Double; ARowColor: TColor); // HIT money-as-float
begin
  Texts;
end;

function Empty(P: PVariant; C: PChar): Boolean;
begin
  Result:= P^ = Null; // HIT null-compare
  if C^ = NULL then Result:= False;
end;

end.
