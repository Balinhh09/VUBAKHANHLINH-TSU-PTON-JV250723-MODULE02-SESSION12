CREATE DATABASE ecommerce;
USE ecommerce;

-- 1. Bảng customers (Khách hàng)
CREATE TABLE customers (
    customer_id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(255) NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    phone VARCHAR(20),
    address TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

insert into customers(name,email,phone,address) values
('Nguyen Van A','A@gmail.com','0901234567','Hà Giang'),
('Tran Van B','B@gmail.com','0102244668','Lào Cai'),
('Le Van C','C@gmail.com','9911233547','Hà Nội'),
('Nguyen Thi D','D@gmail.com','0951264577','Thanh Hoá'),
('Tran Thi E','E@gmail.com','0908234967','Bình Phước'),
('Le Thi G','G@gmail.com','0901034561','Cao Bằng'),
('Dang Van H','H@gmail.com','1201331461','Hải Phòng');

-- 2. Bảng orders (Đơn hàng)
CREATE TABLE orders (
    order_id INT PRIMARY KEY AUTO_INCREMENT,
    customer_id INT NOT NULL,
    order_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    total_amount DECIMAL(10,2) DEFAULT 0,
    status ENUM('Pending', 'Completed', 'Cancelled') DEFAULT 'Pending',
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id) ON DELETE CASCADE
);

insert into orders(customer_id,total_amount,status) values
(1,5.00,'Pending'),
(6,16.00,'Pending'),
(7,7.00,'Completed'),
(2,18.00,'Completed'),
(3,19.00,'Cancelled'),
(4,20.00,'Completed'),
(5,21.00,'Pending');

-- 3. Bảng products (Sản phẩm)
CREATE TABLE products (
    product_id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(255) NOT NULL,
    price DECIMAL(10,2) NOT NULL,
    description TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

insert into products(name,price,description) values
('Cucumber',1.00,'From VietNam'),
('Lettuce',2.00,'From Japan'),
('Carrot',3.00,'From China'),
('Apple',5.00,'From Japan'),
('Dragon Fruit',6.00,'From VietNam'),
('Banana',7.00,'From Philipines'),
('Tomato',9.00,'From America');

-- 4. Bảng order_items (Chi tiết đơn hàng)
CREATE TABLE order_items (
    order_item_id INT PRIMARY KEY AUTO_INCREMENT,
    order_id INT NOT NULL,
    product_id INT NOT NULL,
    quantity INT NOT NULL CHECK (quantity > 0),
    price DECIMAL(10,2) NOT NULL,
    FOREIGN KEY (order_id) REFERENCES orders(order_id) ON DELETE CASCADE,
    FOREIGN KEY (product_id) REFERENCES products(product_id)
);

-- 5. Bảng inventory (Kho hàng)
CREATE TABLE inventory (
    product_id INT PRIMARY KEY,
    stock_quantity INT NOT NULL CHECK (stock_quantity >= 0),
    last_updated TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (product_id) REFERENCES products(product_id) ON DELETE CASCADE
);

insert into inventory(product_id,stock_quantity) values
(1,10),
(2,14),
(3,17),
(4,21),
(5,24),
(6,28),
(7,31);

-- 6. Bảng payments (Thanh toán)
CREATE TABLE payments (
    payment_id INT PRIMARY KEY AUTO_INCREMENT,
    order_id INT NOT NULL,
    payment_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    amount DECIMAL(10,2) NOT NULL,
    payment_method ENUM('Credit Card', 'PayPal', 'Bank Transfer', 'Cash') NOT NULL,
    status ENUM('Pending', 'Completed', 'Failed') DEFAULT 'Pending',
    FOREIGN KEY (order_id) REFERENCES orders(order_id) ON DELETE CASCADE
);

-- Tạo Trigger kiểm tra số lượng tồn kho trước khi thêm sản phẩm vào order_items.
-- Nếu không đủ, báo lỗi SQLSTATE '45000'.
delimiter //
create trigger trigger_before_insert_order_items
before insert on order_items
for each row
begin
	declare current_stock int;
    
    select stock_quantity into current_stock
    from inventory
    where product_id = new.product_id;
    
	if new.quantity > current_stock then
    signal sqlstate '45000' set message_text = 'Số lượng tồn kho không đủ';
    end if;
end //
delimiter ;

insert into order_items(order_id,product_id,quantity,price) values
(1,2,35,3.00);

insert into order_items(order_id,product_id,quantity,price) values
(8,5,6,7.00);

-- Tạo Trigger cập nhật total_amount trong bảng orders sau khi thêm một sản phẩm
-- mới vào order_items.
delimiter //
create trigger trigger_after_insert_order_items
after insert on order_items
for each row
begin 
	update orders o
    set o.total_amount =(select sum(oi.quantity * oi.price)
						 from order_items oi
						 where oi.order_id = new.order_id)
    where order_id = new.order_id;
end //
delimiter ;

insert into order_items(order_id,product_id,quantity,price) values
(9,1,7,10.00);

-- Tạo Trigger kiểm tra số lượng tồn kho trước khi cập nhật số lượng sản phẩm
-- trong order_items. Nếu không đủ, báo lỗi SQLSTATE '45000'.
delimiter //
create trigger trigger_before_update_order_items
before update on order_items
for each row
begin 
	declare v_curent_stock int;
    declare v_quantity_change int;
    
    select stock_quantity into v_curent_stock
    from inventory
    where product_id = new.product_id;
    
    set v_quantity_change = new.quantity - old.quantity;
    
    if v_quantity_change > v_current_stock then
		signal sqlstate '45000' set message_text
		= 'Số lượng tồn kho không đủ';
	end if;
end //
delimiter ;

update order_items
set quantity = 7
where product_id = 5;

-- Tạo Trigger cập nhật lại total_amount trong bảng orders khi số lượng hoặc 
-- giá của một sản phẩm trong order_items thay đổi.
delimiter //
create trigger trigger_after_update_order_items
after update on order_items
for each row
begin 
	if old.quantity <> new.quantity or old.price <> new.price then
		update orders o
		set o.total_amount = (select sum(oi.quantity * oi.price)
							  from order_items oi
							  where oi.order_id = new.order_id)
		where o.order_id = new.order_id;
    end if;
end //
delimiter ;

update orders
set total_amount = 14
where order_id = 10;

update orders
set total_amount = 21
where order_id = 12;

-- Tạo Trigger ngăn chặn việc xóa một đơn hàng có trạng thái Completed
-- trong bảng orders. Nếu cố gắng xóa, báo lỗi SQLSTATE '45000'.
delimiter //
create trigger trigger_before_delete_orders
before delete on orders
for each row
begin
	if old.status = 'Completed' then
		signal sqlstate '45000' set message_text =
        'Không thể xoá đơn hàng đã hoàn thành.';
	end if;
end //
delimiter ;

delete from orders
where order_id = 11;

delete from orders
where order_id = 14;

-- Tạo Trigger hoàn trả số lượng sản phẩm vào kho (inventory) sau khi một
-- sản phẩm trong order_items bị xóa.
delimiter //
create trigger trigger_after_delete_order_items
after delete on order_items
for each row
begin
	update inventory
    set stock_quantity = stock_quantity + old.quantity
    where product_id = old.product_id;
    
    update orders o
    set o.total_amount = (select sum(oi.quantity * oi.price)
						  from order_items oi
                          where order_id = old.order_id)
	where order_id = old.order_id;
end //
delimiter ;

delete from order_items
where order_id = 3;

-- Sử dụng lệnh DROP TRIGGER để xóa tất cả các Trigger đã tạo.
drop trigger trigger_before_insert_order_items;
drop trigger trigger_after_insert_order_items;
drop trigger trigger_before_update_order_items;
drop trigger trigger_after_update_order_items;
drop trigger trigger_before_delete_orders;
drop trigger trigger_after_delete_order_items;