unit uObjProp;

{ `Obj.Prop := X` puts X into one member of Obj, not into every member. A line that ends in // HIT must be reported by
  taint-sql-injection; every other line must not. }

interface

uses
  Classes;

type
  TConn = class
    ConnectionString: string;
  end;

  TTree = class
    Caption: string;
  end;

  TParts = class
  private
    FName: string;
    FCity: string;
    function GetShown: string;
  public
    Conn: TConn;
    Tree: TTree;
    property Name: string read FName write FName;
    property Heading: string read FName;
    property City: string read FCity write FCity;
    property Shown: string read GetShown;
  end;

  TQuery = class
    SQL: TStringList;
  end;

  TMain = class
  private
    FOther: TParts;
    FSame: TParts;
    FDeep: TParts;
    FWhole: TTree;
    FHanded: TTree;
    FList: TStringList;
    FNames: TParts;
    FGetter: TParts;
    FCities: TParts;
    FReplaced: TTree;
    FQuery: TQuery;
  public
    procedure WriteAll;
    procedure ReadOther;
    procedure ReadSame;
    procedure ReadDeep;
    procedure ReadWhole;
    procedure ReadReplaced;
    procedure ReadList;
    procedure ReadNames;
    procedure ReadCity;
    procedure ReadGlobals;
  end;

function TextOf(pTree: TTree): string;

implementation

var
  GOther: TParts;
  GSame: TParts;

function TParts.GetShown: string;
begin
  Result:= '*' + FName;
end;

function TextOf(pTree: TTree): string;
begin
  Result:= pTree.Caption;
end;

function NewTree(const pText: string): TTree;
begin
  Result:= TTree.Create;
  Result.Caption:= pText;
end;

procedure TMain.WriteAll;
begin
  FOther.Conn.ConnectionString:= ParamStr(1);
  FSame.Tree.Caption:= ParamStr(1);
  FDeep.Tree:= NewTree(ParamStr(1));
  FWhole.Caption:= ParamStr(1);
  FHanded.Caption:= ParamStr(1);
  FReplaced:= NewTree(ParamStr(1));
  FList.Text:= ParamStr(1);
  FNames.Name:= ParamStr(1);
  FGetter.Name:= ParamStr(1);
  FCities.City:= ParamStr(1);
  GOther.Conn.ConnectionString:= ParamStr(1);
  GSame.Tree.Caption:= ParamStr(1);
end;

procedure TMain.ReadOther;
begin
  FQuery.SQL.Text:= FOther.Tree.Caption;
  FQuery.SQL.Text:= FOther.Conn.ConnectionString; // HIT
end;

procedure TMain.ReadSame;
begin
  FQuery.SQL.Text:= FSame.Tree.Caption; // HIT
  FQuery.SQL.Text:= FSame.Conn.ConnectionString;
end;

{ the member that holds the object was written as a whole }
procedure TMain.ReadDeep;
begin
  FQuery.SQL.Text:= FDeep.Tree.Caption; // HIT
end;

{ the object is handed on: what is read there is not known here }
procedure TMain.ReadWhole;
begin
  FQuery.SQL.Text:= TextOf(FWhole); // HIT
end;

procedure TMain.ReadReplaced;
begin
  FQuery.SQL.Text:= FReplaced.Caption; // HIT
end;

{ the members of a string list show the same text }
procedure TMain.ReadList;
begin
  FQuery.SQL.Text:= FList.CommaText; // HIT
  FQuery.SQL.Text:= FList[0]; // HIT
  FQuery.SQL.Text:= FList.Strings[1]; // HIT
end;

{ two properties of one field }
procedure TMain.ReadNames;
begin
  FQuery.SQL.Text:= FNames.Heading; // HIT
  FQuery.SQL.Text:= FGetter.Shown; // HIT
end;

procedure TMain.ReadCity;
begin
  FQuery.SQL.Text:= FCities.Name;
end;

procedure TMain.ReadGlobals;
begin
  FQuery.SQL.Text:= GOther.Tree.Caption;
  FQuery.SQL.Text:= GSame.Tree.Caption; // HIT
end;

end.