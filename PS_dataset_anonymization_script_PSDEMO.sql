/*
 1. NOTE: THIS SCRIPT WILL MAKE PERMANENT CHANGES TO THE DATA IN TABLES, THEREFORE IT SHOULD BE EXECUTED ON A TRAINING/DEMO/TESTING POWERSCHOOL DATABASES, AND NOT ON THE LIVE/PRODUCTION DATABASE.
 2. Description: This script is to anonymize Powerschool database in a non-production environment. 
 3. How to run: the script can be run with SQL Command Line (SQL*Plus) 
            a. cmd >> cd to the folder where the script resides
            b. Connect to the database using PS user (i.e., sqlplus ps/pwd@ps-demo.ocsb.ca:1521/pstest4)
            b. Run the script: @PS_dataset_anonymization_script.sql
			d. Once the script is completed, review the results and check for any errors in the results.log file located in the same folder as the script.
 4. Information to be anonymized: https://docs.google.com/spreadsheets/d/1BywZwu4vBhDkAYRZ6wGShy6sfuWk2USr/edit#gid=1998727151
 5. Modification history:
		Chloe Le   Feb 14, 2024  Completed the script
		Chloe Le   Feb 23, 2024  Revise the script to improve the performance
		Chloe Le   Mar 07, 2024  Anonymize teacher loginid and existing contacts that are not associated with any students
		Chloe Le   Sep 04, 2024  Fix updating the field lastfirst in tables: students and users
		Chloe Le   May 28, 2025  Anonymize student attendance comments
		Chloe Le   Apr 13, 2026  Uncheck LDAP for all users except for CSS and AppAdmin
		
    
*/

spool results.log
select systimestamp from dual;

CREATE SEQUENCE student_oen_seq
  MINVALUE 100000000 -- 9 digits
  MAXVALUE 999999999
  START WITH 100000000
  INCREMENT BY 1
  CYCLE
  CACHE 20;
 
CREATE SEQUENCE student_number_seq
  MINVALUE 100000 -- 6 digits
  MAXVALUE 999999
  START WITH 100000
  INCREMENT BY 1
  CYCLE
  CACHE 20;
  
CREATE SEQUENCE teacher_men_seq
  MINVALUE 100000000 -- 9 digits
  MAXVALUE 999999999
  START WITH 100000000
  CYCLE
  INCREMENT BY 1
  CACHE 20;

CREATE SEQUENCE teacher_number_seq
  MINVALUE 10000 -- 5 digits
  MAXVALUE 99999
  START WITH 10000
  INCREMENT BY 1
  CYCLE
  CACHE 20;

CREATE SEQUENCE phone_seq
  MINVALUE 1000000 
  MAXVALUE 9999999
  START WITH 1000000
  INCREMENT BY 1
  CACHE 20;  
 
CREATE SEQUENCE street_num_seq
  MINVALUE 1
  MAXVALUE 99999999
  START WITH 1
  INCREMENT BY 1
  CACHE 20;
  
@@disable_all_triggers.sql

DECLARE
   v_count NUMBER;
   v_count_tmp NUMBER;
   v_random_oen varchar(9);
   v_student_number number;
   v_random_men varchar(9);
   v_random_studentnumber number;
   v_random_teachernumber varchar(9);
   v_phone_num char(7);
   v_random_phone VARCHAR(12);
   TYPE t_name_array IS VARRAY(100) OF VARCHAR2(100);
   v_last_names t_name_array := t_name_array('Smith', 'Johnson', 'Williams', 'Brown', 'Jones', 'Miller', 'Davis', 'Garcia', 'Rodriguez', 'Wilson', 'Martinez', 'Anderson', 'Taylor', 'Thomas', 'Hernandez', 'Moore', 'Martin', 'Jackson', 'Thompson', 'White', 'Lopez', 'Lee', 'Gonzalez', 'Harris', 'Clark', 'Lewis', 'Robinson', 'Walker', 'Perez', 'Hall', 'Young', 'Allen', 'Sanchez', 'Wright', 'King', 'Scott', 'Green', 'Baker', 'Adams', 'Nelson', 'Hill', 'Ramirez', 'Campbell', 'Mitchell', 'Roberts', 'Carter', 'Phillips', 'Evans', 'Turner', 'Torres', 'Parker', 'Collins', 'Edwards', 'Stewart', 'Flores', 'Morris', 'Nguyen', 'Murphy', 'Rivera', 'Cook', 'Rogers', 'Morgan', 'Peterson', 'Cooper', 'Reed', 'Bailey', 'Bell', 'Gomez', 'Kelly', 'Howard', 'Ward', 'Cox', 'Diaz', 'Richardson', 'Wood', 'Watson', 'Brooks', 'Bennett', 'Gray', 'James', 'Reyes', 'Cruz', 'Hughes', 'Price', 'Myers', 'Long', 'Foster', 'Sanders', 'Ross', 'Morales', 'Powell', 'Sullivan', 'Russell', 'Ortiz', 'Jenkins', 'Gutierrez', 'Perry', 'Butler', 'Barnes', 'Fisher');
   v_random_street VARCHAR2(60);
   v_random_zip VARCHAR2(10);
   v_random_string VARCHAR2(6);
   v_parent_counter NUMBER := 1;
   v_addr_counter NUMBER :=1;
   v_max_standardgradesectioncomment number;
   v_batch_records number :=0;
BEGIN 
   
   --Anonymize students' names, parents' names
   v_count := 1;   
   FOR i IN (SELECT dcid, id, student_number FROM STUDENTS order by grade_level desc)
   LOOP    
      -- Anonymize the student's prefered name
      v_random_string := DBMS_RANDOM.STRING('U', 5);
      UPDATE STUDENTS 
      SET first_name = 'Anonymous ' || v_random_string, 
          middle_name = '', 
          last_name = v_last_names(MOD(v_count, 100) + 1),
          --lastfirst = 'Anonymous ' || v_random_string || ' ' || v_last_names(MOD(v_count, 100) + 1)
		  lastfirst = v_last_names(MOD(v_count, 100) + 1) || ', ' || 'Anonymous ' || v_random_string
      WHERE dcid = i.dcid;	  
	  
      
      UPDATE PERSON 
      SET firstname = 'Anonymous ' || v_random_string, 
          middlename = '', 
          lastname = v_last_names(MOD(v_count, 100) + 1)
      WHERE id in (select person_id from students where dcid = i.dcid);
      
      -- Anonymize the student's legal name
      UPDATE S_ON_STU_X 
      SET legal_first_name = 'Anonymous ' || v_random_string,
          legal_middle_name = '',
          legal_last_name = v_last_names(MOD(v_count, 100) + 1)
      WHERE studentsdcid = i.dcid;
      
      -- Anonymize parents' names     
      FOR j IN (SELECT personid FROM studentcontactassoc WHERE studentdcid = i.dcid)
      LOOP
         v_random_string := DBMS_RANDOM.STRING('U', 5);
         UPDATE PERSON 
         SET firstname = 'Anonymous P ' || v_random_string,
             middlename = '', 
             lastname = v_last_names(MOD(v_count, 100) + 1)
         WHERE id = j.personid;
      END LOOP; 
      
      --ANONYMIZE TRANSPORTATION (DRIVER NAME)
       UPDATE TRANSPORTATION SET drivername = 'Anonymous P ' || v_random_string || ' ' || v_last_names(MOD(v_count, 100) + 1) WHERE drivername is not null and studentid=i.id;
       
      v_count := v_count + 1;  
     
   END LOOP;
   commit; 

   -- Anonymize existing contacts that are not associated with any students 
   v_count := 1;   
   FOR i IN (select id from person where firstname not like 'Anony%')
   LOOP         
      UPDATE PERSON 
      SET firstname = 'Anonymous G ' || DBMS_RANDOM.STRING('U', 5), 
          middlename = '', 
          lastname = v_last_names(MOD(v_count, 100) + 1)
      WHERE id = i.id;       
      v_count := v_count + 1;      
   END LOOP;
   commit;   
   
   -- Anonymize the student's OEN by replacing it by a string that is generated randomly
   UPDATE STUDENTS SET state_studentnumber = TO_CHAR(student_oen_seq.NEXTVAL);
   commit;
      
   -- Anonymize the 'dob' field by setting the day and month to '10 October' of their birth year
   UPDATE Students 
   SET dob = TO_DATE(EXTRACT(YEAR FROM dob) || '-10-10', 'YYYY-MM-DD') 
   WHERE dob is not null;
   commit;
   
   -- Anonymize the 'home_phone' field by replacing it with a phone number that is generated randomly
   FOR i IN (SELECT dcid, id, home_phone FROM STUDENTS where home_phone is not null)
   LOOP
      -- Generate a random phone number in the format 780-938-4178
      v_phone_num := TO_CHAR(phone_seq.NEXTVAL);
      v_random_phone := '613-' || SUBSTR(v_phone_num, 1, 3) || '-' || SUBSTR(v_phone_num, 4, 4);
      
      -- Anonymize the home_phone field with the generated phone number
      UPDATE STUDENTS SET home_phone = v_random_phone WHERE dcid = i.dcid;
      UPDATE personphonenumberassoc SET phonenumberasentered = v_random_phone
            WHERE personid in (select person_id from students where dcid = i.dcid)
            and phonenumberasentered is not null;
            
      -- Anonymize parents' phone number
      UPDATE personphonenumberassoc SET phonenumberasentered = v_random_phone
            WHERE personid in (select personid from studentcontactassoc where studentdcid = i.dcid)
            AND phonenumberasentered is not null;
            
     --ANONYMIZE TRANSPORTATION (CONTACT NUMBER)
       UPDATE TRANSPORTATION SET contactnumber = v_random_phone WHERE contactnumber is not null and studentid=i.id;
   END LOOP;
   commit;
   
   -- Anonymize student's address, parents' addresses
   FOR i IN (SELECT dcid, id, street, city, state, zip FROM STUDENTS where (street is not null or zip is not null))
   LOOP
      v_addr_counter :=1;
      v_random_street := TO_CHAR(street_num_seq.nextval) || ' ' || 
                         DBMS_RANDOM.STRING('U', TRUNC(DBMS_RANDOM.VALUE(5,11))) || '  Anonymous Street';
      v_random_zip := DBMS_RANDOM.STRING('U', 1) || 
                      TO_CHAR(TRUNC(DBMS_RANDOM.VALUE(1,9))) || 
                      DBMS_RANDOM.STRING('U', 1) || ' ' || 
                      TO_CHAR(TRUNC(DBMS_RANDOM.VALUE(0,9))) || 
                      DBMS_RANDOM.STRING('U', 1) || 
                      TO_CHAR(TRUNC(DBMS_RANDOM.VALUE(1,9)));
      -- Anonymize student and parent addresses          
      UPDATE STUDENTS SET street = v_random_street, city = 'Ottawa', zip = v_random_zip WHERE dcid = i.dcid;
      UPDATE STUDENTS SET mailing_street = v_random_street, mailing_city = 'Ottawa', mailing_zip = v_random_zip WHERE (mailing_street is not null or mailing_zip is not null) and dcid = i.dcid;
            
      FOR k IN (SELECT DISTINCT personaddressid
                FROM 
                    (
                        (SELECT p.personaddressid FROM personaddressassoc p, students s 
                                WHERE p.personid = s.person_id AND s.dcid = i.dcid)
                        UNION 
                        (select psa.personaddressid from studentcontactassoc sca, personaddressassoc psa 
                                where sca.studentdcid = i.dcid and sca.personid=psa.personid)
                    )
                 ORDER BY personaddressid
                )
         LOOP
            IF v_addr_counter > 1 THEN
               v_random_street := TO_CHAR(street_num_seq.nextval) || ' ' || 
                                  DBMS_RANDOM.STRING('U', TRUNC(DBMS_RANDOM.VALUE(5,11))) || ' Anonymous Street';
               v_random_zip := DBMS_RANDOM.STRING('U', 1) || 
                               TO_CHAR(TRUNC(DBMS_RANDOM.VALUE(1,9))) || 
                               DBMS_RANDOM.STRING('U', 1) || ' ' || 
                               TO_CHAR(TRUNC(DBMS_RANDOM.VALUE(0,9))) || 
                               DBMS_RANDOM.STRING('U', 1) || 
                               TO_CHAR(TRUNC(DBMS_RANDOM.VALUE(1,9)));              
            END IF;
            UPDATE PERSONADDRESS SET street = v_random_street, city = 'Ottawa', postalcode = v_random_zip 
                    WHERE personaddressid = k.personaddressid
                    AND (street is not null or postalcode is not null);           
            v_addr_counter := v_addr_counter + 1;
         END LOOP;
           
      --ANONYMIZE TRANSPORTATION (ADDRESS)
      UPDATE TRANSPORTATION SET address = v_random_street || ' Ottawa ' || v_random_zip WHERE address is not null and studentid=i.id;              
   
   END LOOP;
   UPDATE U_DEF_EXT_STUDENTS SET apartment_on = '' where apartment_on is not null;
   commit;
   
   -- Anonymize relationship note
   UPDATE STUDENTCONTACTDETAIL SET relationshipnote = 'Data has been anonymized' where relationshipnote is not null;
   commit;
   
   -- Anonymize student's and parents' email addresses
   UPDATE U_DEF_EXT_STUDENTS u
        SET student_email_on = (
                                SELECT LOWER(REPLACE(s.first_name, ' ', '.')) || '.' || LOWER(REPLACE(s.last_name, ' ', '.')) || SUBSTR(u.student_email_on, INSTR(u.student_email_on, '@')) 
                                FROM STUDENTS s
                                WHERE s.dcid = u.studentsdcid
                                )
        WHERE u.student_email_on IS NOT NULL;
		
   UPDATE U_DEF_EXT_STUDENTS u
        SET STUDENT_PERSONAL_EMAIL_ON = (
                                SELECT LOWER(REPLACE(s.first_name, ' ', '.')) || '.' || LOWER(REPLACE(s.last_name, ' ', '.')) || SUBSTR(u.STUDENT_PERSONAL_EMAIL_ON, INSTR(u.STUDENT_PERSONAL_EMAIL_ON, '@')) 
                                FROM STUDENTS s
                                WHERE s.dcid = u.studentsdcid
                                )
        WHERE u.STUDENT_PERSONAL_EMAIL_ON IS NOT NULL;
		
   UPDATE PSM_StudentContact 
        SET EMAIL = 'anonymous' || id || SUBSTR(email, INSTR(email, '@'))
        WHERE EMAIL IS NOT NULL;
   
   UPDATE EMAILADDRESS SET emailaddress = 'anonymous' || emailaddressid || SUBSTR(emailaddress, INSTR(emailaddress, '@')) WHERE emailaddress IS NOT NULL;
		
   commit;
   
   -- Anonymize student's medical info
   UPDATE U_DEF_EXT_STUDENTS SET epipen_location_on = 'Data has been anonymized' where epipen_location_on is not null;
   UPDATE U_DEF_EXT_STUDENTS SET inhaler_location_on = 'Data has been anonymized' where inhaler_location_on is not null;
   UPDATE STUDENTCOREFIELDS SET medical_considerations = 'Data has been anonymized' where medical_considerations is not null;
   UPDATE STUDENTS SET alert_medical = 'Data has been anonymized' where alert_medical is not null;
   UPDATE STUDENTS SET ALERT_DISCIPLINE = 'Data has been anonymized' where ALERT_DISCIPLINE is not null;
   UPDATE STUDENTS SET ALERT_GUARDIAN = 'Data has been anonymized' where ALERT_GUARDIAN is not null;
   UPDATE STUDENTS SET ALERT_OTHER = 'Data has been anonymized' where ALERT_OTHER is not null;
   commit;
   
   -- Anonymize student's other info
   UPDATE U_DEF_EXT_STUDENTS SET other_info_on = 'Data has been anonymized' where other_info_on is not null;
    
   --Anonymize incident info (TITLE, DESCRIPTION, PRINCIPAL RECOMMENDATION)
   UPDATE INCIDENT set incident_title = 'Data has been anonymized' where incident_title is not null;
   UPDATE INCIDENT set incident_detail_desc = 'Data has been anonymized' where incident_detail_desc is not null;
   UPDATE INCIDENT set location_details = 'Data has been anonymized' where location_details is not null;
   --UPDATE INCIDENT set created_by = 'anonymous' where created_by is not null;
   --UPDATE INCIDENT set last_modified_by = 'anonymous' where last_modified_by is not null; 
   UPDATE INCIDENT set entry_author = 'anonymous' where entry_author is not null;
   commit;
   
    --ANONYMIZE OTHER TRANSPORTATION INFO (DESCRIPTION AND SPECIAL INSTRUCTIONS)
   UPDATE TRANSPORTATION SET description = 'Data has been anonymized' WHERE description is not null;
   UPDATE TRANSPORTATION SET specialinstructions = 'Data has been anonymized' WHERE specialinstructions is not null;
      
   --ANONYMIZE LOG ENTRIES (TITLE, LOG ENTRY TEXT)
   UPDATE LOG SET entry = 'Data has been anonymized' where entry is not null;
   UPDATE LOG SET subject = 'Anonymized' where subject is not null;
   UPDATE LOG SET entry_author = 'Anonymous' where entry_author is not null;
   
   --ANONYMIZE FAMILY WELCOME CENTER (ASSESSOR, INITIAL ASSESSMENT)
   UPDATE U_DEF_EXT_STUDENTS SET fwc_assessor_on = 'Anonymous' where fwc_assessor_on is not null;
   UPDATE U_DEF_EXT_STUDENTS SET fwc_other_assessment_info_ON = 'Data has been anonymized' where fwc_other_assessment_info_ON is not null;
   
   --ANONYMIZE COMMUNITY HOURS (PHONE NUMBER, SUPERVISOR)
   UPDATE S_ON_STU_COMMUNITY_HOURS_C SET phone_number = '111-222-3333' where phone_number is not null;
   UPDATE S_ON_STU_COMMUNITY_HOURS_C SET supervisor = 'Anonymous' where supervisor is not null;
   commit;
   
   --ANONYMIZE TEACHER INFO NAME
   v_count := 1;  
   FOR i IN (SELECT dcid FROM USERS)
   LOOP    
      -- Anonymize teacher name
      v_random_string := DBMS_RANDOM.STRING('U', 5);
      UPDATE USERS 
      SET first_name = 'Anonymous ST ' || v_random_string, 
          middle_name = '', 
          last_name = v_last_names(MOD(v_count, 100) + 1),
          --lastfirst = 'Anonymous ST ' || v_random_string || ' ' || v_last_names(MOD(v_count, 100) + 1)
		  lastfirst = v_last_names(MOD(v_count, 100) + 1) || ', ' || 'Anonymous ST ' || v_random_string
      WHERE dcid = i.dcid;       
      v_count := v_count + 1;
   END LOOP;
   
   -- Anonymize teacher number (employee id)
   UPDATE USERS SET teachernumber = teacher_number_seq.nextval WHERE teachernumber is not null;
   UPDATE s_on_usr_x SET board_employee_num = (SELECT teachernumber FROM USERS WHERE s_on_usr_x.usersdcid = dcid)
   		where board_employee_num is not null;       
  
   
   -- Anonymize teacher address
   UPDATE USERS SET street = TO_CHAR(TRUNC(DBMS_RANDOM.VALUE(1,999))) || ' ' || 
					 DBMS_RANDOM.STRING('U', TRUNC(DBMS_RANDOM.VALUE(1,10))) || ' Anonymous Street', 
                     city = 'Ottawa', 
                     zip = DBMS_RANDOM.STRING('U', 1) || 
				  TO_CHAR(TRUNC(DBMS_RANDOM.VALUE(1,9))) || 
				  DBMS_RANDOM.STRING('U', 1) || ' ' || 
				  TO_CHAR(TRUNC(DBMS_RANDOM.VALUE(0,9))) || 
				  DBMS_RANDOM.STRING('U', 1) || 
				  TO_CHAR(TRUNC(DBMS_RANDOM.VALUE(1,9))) 
   WHERE (street is not null or zip is not null);
   COMMIT;

   -- Anonymize teacher email
   UPDATE USERS u
	SET email_addr = (
							SELECT LOWER(REPLACE(s.first_name, ' ', '.')) || '.' || LOWER(REPLACE(s.last_name, ' ', '.')) || SUBSTR(u.email_addr, INSTR(u.email_addr, '@')) 
							FROM USERS s
							WHERE s.dcid = u.dcid
							)
	WHERE u.email_addr IS NOT NULL;
   
   -- Anonymize teacher login id except for CSS and AppAdmin
   update users 
    set teacherloginid = 'e' || teachernumber 
    where (loginid not in ('e24083', 'e23911', 'e24512', 'e34949', 'e40144', 
							'e33846', 'e18518', 'e20349', 'e21988', 'e27037', 
							'e34926', 'e26203', 'e34020', 'e14540')
						and teacherloginid is not null and teachernumber is not null)
		or (loginid is null and teacherloginid is not null and teachernumber is not null);
		
    -- Anonymize teacher MEN
   UPDATE s_on_usr_x SET men = TO_CHAR(teacher_men_seq.NEXTVAL) WHERE men is not null; 
   commit;	 
     
    -- Remove LDAP for all staff except for CSS and AppAdmin
	update users
		set ADMINLDAPENABLED = 0, TEACHERLDAPENABLED = 0
		where loginid not in ('e24083', 'e23911', 'e24512', 'e34949', 'e40144', 
							'e33846', 'e18518', 'e20349', 'e21988', 'e27037', 
							'e34926', 'e26203', 'e34020', 'e14540')
	commit;
     
     --Anonymize historical grades comment value	
     FOR i IN (SELECT DISTINCT SCHOOLID FROM STOREDGRADES)
     LOOP
          UPDATE STOREDGRADES SET comment_value = 'Data has been anonymized' WHERE schoolid = i.schoolid; 
          COMMIT;
     END LOOP;   
 
     --Anonymize standard grades comment value
     SELECT MAX(studentsdcid) INTO v_max_standardgradesectioncomment from standardgradesectioncomment;
     WHILE v_batch_records < v_max_standardgradesectioncomment LOOP
          UPDATE standardgradesectioncomment SET commentvalue = 'Data has been anonymized' 
          WHERE studentsdcid between v_batch_records + 1 and v_batch_records + 5000;
          v_batch_records := v_batch_records + 5000;
          COMMIT;
     END LOOP; 
	 commit;
	
	--Anonymize student attendance comments
	FOR i IN (SELECT DISTINCT SCHOOLID, YEARID FROM attendance)
	LOOP
		  UPDATE attendance 
		  SET att_comment = 'Data has been anonymized' 
		  WHERE schoolid = i.schoolid 
		  and yearid=i.yearid 
		  and att_comment is not null; 
          
		COMMIT;
	END LOOP;	 
     
   COMMIT;
 
--EXCEPTION
--   WHEN OTHERS THEN
--      DBMS_OUTPUT.PUT_LINE('An error occurred: ' || SQLERRM);
END;
/

drop sequence student_oen_seq;
drop sequence student_number_seq;
drop sequence teacher_men_seq;
drop sequence teacher_number_seq;
drop sequence phone_seq;
drop sequence street_num_seq;

@@enable_all_triggers.sql

select systimestamp from dual;
spool off;