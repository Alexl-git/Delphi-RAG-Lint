unit Values;

interface

type
  TNode = class
  end;

  TNum = class(TNode)
    constructor Create(AValue: Integer); overload;
    constructor Create(const AValue: string); overload;
  end;

  TOption = (opNone, opSkip);
  {$SCOPEDENUMS ON}
  TScoped = (None, Skip);
  {$SCOPEDENUMS OFF}

  TTextHelper = record helper for string
    class function Glue(const ASep: string; const AParts: array of const): string; overload; static;
    class function Glue(const ASep: string; const AParts: array of string): string; overload; static;
    function Cut(AFrom: Integer): string;
  end;

  TWalk<T> = class
  end;

  IWalk<T> = interface
  end;

  TBox<T> = class(TWalk<T>)
    procedure Add(const AItems: array of T); overload;
    procedure Add(const ABox: TWalk<T>); overload;
    procedure Add(const ABox: IWalk<T>); overload;
    function ToArray: TArray<T>;
  end;

  TPlan = class
  private
    FNames: TArray<string>;
  public
    property Names: TArray<string> read FNames;
    function Both: TArray<string>;
  end;

  TOut = class
    procedure Put(const AKey: string; const AValue: string); overload;
    procedure Put(const AKey: string; const AValue: TNode); overload;
    procedure Put(const AKey: string; AValue: Integer); overload;
    procedure Opt(AFrom: Integer); overload;
    procedure Opt(AOption: TOption); overload;
    procedure Opt(AOption: TScoped); overload;
    procedure One(AValue: Char); overload;
    procedure One(const AValue: string); overload;
    procedure One(AValue: TNode); overload;
    procedure Load(var ABuffer; ACount: Longint); overload;
    procedure Load(var ABuffer; ACount: NativeInt); overload;
  end;

procedure Work(AOut: TOut; APlan: TPlan; ABox: TBox<string>; const AText: string; const AList: TArray<string>);

implementation

procedure Work(AOut: TOut; APlan: TPlan; ABox: TBox<string>; const AText: string; const AList: TArray<string>);
var
  Size: Integer;
begin
  AOut.Put('a', TNum.Create(1));
  AOut.Put('a', TNum.Create('b'));
  AOut.Put('a', string.Glue(', ', AList));
  AOut.Put('a', AText.Cut(2));
  AOut.Opt(TOption.opSkip);
  AOut.Opt(TScoped.Skip);
  AOut.One(string.Glue(', ', ABox.ToArray));
  string.Glue(', ', APlan.Names);
  string.Glue(', ', APlan.Both);
  string.Glue(', ', APlan.Names + AList);
  string.Glue(', ', Copy(AList, 0, 2));
  string.Glue(', ', ['ab', AText, AText.Cut(1)]);
  for var C in AText do AOut.One(C);
  ABox.Add(ABox);
  ABox.Add(AList);
  ABox.Add(TBox<string>.Create);
  AOut.Load(Size, SizeOf(Size));
  AOut.Load(Size, Length(AList));
end;

end.