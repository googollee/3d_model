// 58mm 接粉布粉环（WDT）
// 打印朝向：叶片在床面；使用时翻转，套筒插入粉碗，旋转主体完成布粉。

$fn = 100;
eps = 0.01;

// ---------- 基本尺寸 ----------
dosing_cup_outter   = 60;    // 接粉杯外径
filter_basket_inner = 58.5;  // 粉碗内径
thickness           = 10;    // 外环径向总厚度（直径方向）

// ---------- 配合间隙 ----------
cup_clearance    = 0;    // 固定环内径相对接粉杯外径的余量
sleeve_clearance = 0;    // 套筒外径相对粉碗内径的余量
pin_clearance    = 0.3;  // 定位孔直径 - 定位销直径

// ---------- 固定环（接粉杯一侧）----------
ring_height = 5;
pin_d       = 2.7;
pin_height  = 2.5;   // 露出固定环顶面的高度
pin_embed   = 0.5;   // 埋入固定环的深度
pin_count   = 4;

// 胶槽：开在固定环带销的一面，沿圆周分段，到销前断开
glue_groove_enable  = true;
glue_groove_width   = 1.8;
glue_groove_depth   = 0.8;   // 取层高整数倍
glue_groove_pin_gap = 1.5;   // 槽端到销边缘的距离

// ---------- 主体环 ----------
body_height     = 18.5;
pin_hole_depth  = 3;

// ---------- 防滑凸台（主体外圈）----------
grip_enable = true;
grip_count  = 24;    // 凸台数量
grip_d      = 3;     // 凸台为半埋圆柱，直径
grip_depth  = 1.5;   // 凸出主体外圆的高度（<= grip_d）

// ---------- 插入套筒 ----------
sleeve_height = 25;   // 总高，比主体高出部分插入粉碗
sleeve_wall   = 0.5;

// ---------- 叶片 ----------
blade_count  = 3;
blade_width  = 2;     // 菱形底的方形边长
blade_height = 3;     // 菱形之上矩形部分的高度

// ---------- 针孔 ----------
needle_d       = 1.7;
needle_count   = 9;     // 沿叶片轮流分布的针数
needle_r_min   = 2;     // 最内一根针的半径
needle_r_max   = 26.6;  // 最外一根（非贴壁）针的半径
needle_floor   = 1.5;   // 针孔底部离床面高度
edge_needle    = true;  // 是否加贴壁针（放在第 0 片叶片上）
edge_margin    = 0.4;   // 贴壁针孔边缘到主体内壁的实料厚度

// ---------- 派生尺寸 ----------
body_od     = dosing_cup_outter + thickness;
ring_id     = dosing_cup_outter + cup_clearance;
sleeve_od   = filter_basket_inner - sleeve_clearance;
sleeve_id   = sleeve_od - 2*sleeve_wall;
body_id     = sleeve_id;
pin_r       = (body_od/2 + dosing_cup_outter/2) / 2;  // 定位销位于外环壁厚中线
blade_len   = sleeve_od/2;
blade_top   = blade_width/sqrt(2) + blade_height;
needle_step = (needle_r_max - needle_r_min) / (needle_count - 1);
glue_groove_r = pin_r;  // 与销同圈，居环宽中线
glue_gap_a  = (pin_d/2 + glue_groove_pin_gap) / glue_groove_r * 180 / PI;  // 槽端离销中心的角度
edge_r      = body_id/2 - needle_d/2 - edge_margin;
grip_r      = body_od/2 + grip_depth - grip_d/2;  // 凸台圆柱中心半径
body_max_r  = body_od/2 + (grip_enable ? grip_depth : 0);

module tube(od, id, h) {
  linear_extrude(height=h)
  difference() {
    circle(d=od);
    circle(d=id);
  }
}

module polar(n) {
  for (i=[0:n-1]) rotate([0, 0, i*360/n]) children();
}

// 固定环：套在接粉杯上，定位销插入主体底面
module cup_ring() {
  difference() {
    tube(body_od, ring_id, ring_height);
    if (glue_groove_enable)
      polar(pin_count)
      rotate([0, 0, glue_gap_a])
      translate([0, 0, ring_height - glue_groove_depth])
      rotate_extrude(angle=360/pin_count - 2*glue_gap_a)
      translate([glue_groove_r - glue_groove_width/2, 0])
      square([glue_groove_width, glue_groove_depth + eps]);
  }
  polar(pin_count)
  translate([pin_r, 0, ring_height - pin_embed])
  cylinder(d=pin_d, h=pin_embed + pin_height);
}

// 主体环，底面带定位孔，外圈一圈竖向防滑凸台
module body() {
  difference() {
    union() {
      tube(body_od, body_id, body_height);
      if (grip_enable)
        polar(grip_count)
        translate([grip_r, 0, 0])
        cylinder(d=grip_d, h=body_height, $fn=24);
    }
    polar(pin_count)
    translate([pin_r, 0, -eps])
    cylinder(d=pin_d + pin_clearance, h=pin_hole_depth);
  }
}

// 插入粉碗的套筒
module sleeve() {
  tube(sleeve_od, sleeve_id, sleeve_height);
}

// 放射状叶片：菱形尖朝床面（使用时朝接粉杯，劈开落粉）
module blades() {
  polar(blade_count)
  translate([blade_len/2, 0, blade_width/sqrt(2)])
  union() {
    rotate([45, 0, 0])
    cube([blade_len, blade_width, blade_width], center=true);

    translate([0, 0, blade_height/2])
    cube([blade_len, blade_width*sqrt(2), blade_height], center=true);
  }
}

module needle_hole(r) {
  translate([r, 0, needle_floor])
  cylinder(d=needle_d, h=blade_top - needle_floor + eps);
}

// 针孔：第 i 根针放在第 i%blade_count 片叶片上，半径逐根递增，
// 旋转一圈时各针扫过的同心圆互不重叠。
module needle_holes() {
  for (i=[0:needle_count-1])
    rotate([0, 0, i*360/blade_count])
    needle_hole(needle_r_min + i*needle_step);

  // 贴壁针：第 0 片叶片外段是空的（需保证 needle_count-1 不落在第 0 片上）
  if (edge_needle)
    needle_hole(edge_r);
}

translate([body_max_r + body_od/2 + 2, 0, 0]) cup_ring();

body();
sleeve();
difference() {
  blades();
  needle_holes();
}
