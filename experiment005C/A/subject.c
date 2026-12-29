void select_slot(int data) { int i;
        int buffer[10] = { 0 };
        
        if (data >= 0 && data < (10))
        {
            CHECK(data);
            buffer[data] = 1;
            
            for(i = 0; i < 10; i++)
            {
                printIntLine(buffer[i]);
            }
        }
        else
        {
            printLine("error");
        }
}
